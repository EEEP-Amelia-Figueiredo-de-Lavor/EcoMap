<?php

namespace App\Services\Auth;

use App\Exceptions\BusinessRuleException;
use App\Models\User;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Str;
use PragmaRX\Google2FA\Google2FA;

/**
 * Verificação em duas etapas (TOTP) com códigos de recuperação de uso único.
 */
class TwoFactorService
{
    public function __construct(private readonly Google2FA $google2fa) {}

    /**
     * Inicia a configuração: gera um segredo novo (ainda não confirmado).
     *
     * @return array{secret: string, otpauth_url: string}
     */
    public function start(User $user): array
    {
        if ($user->hasTwoFactorEnabled()) {
            throw new BusinessRuleException('A verificação em duas etapas já está ativada.', 'two_factor_already_enabled', 409);
        }

        $secret = $this->google2fa->generateSecretKey(32);
        $user->forceFill([
            'two_factor_secret' => $secret,
            'two_factor_recovery_codes' => null,
            'two_factor_confirmed_at' => null,
        ])->save();

        return [
            'secret' => $secret,
            'otpauth_url' => $this->google2fa->getQRCodeUrl(config('ecomap.two_factor.issuer'), $user->email, $secret),
        ];
    }

    /**
     * Confirma com o primeiro código do aplicativo e devolve os códigos de
     * recuperação, exibidos uma única vez.
     *
     * @return list<string>
     */
    public function confirm(User $user, string $code): array
    {
        if ($user->hasTwoFactorEnabled()) {
            throw new BusinessRuleException('A verificação em duas etapas já está ativada.', 'two_factor_already_enabled', 409);
        }
        if (! $user->two_factor_secret) {
            throw new BusinessRuleException('Inicie a configuração da verificação em duas etapas.', 'two_factor_not_started', 409);
        }
        if (! $this->verifyTotp($user, $code)) {
            throw new BusinessRuleException('Código incorreto. Confira o código no aplicativo autenticador.', 'two_factor_invalid_code');
        }

        $codes = $this->makeRecoveryCodes();
        $user->forceFill([
            'two_factor_confirmed_at' => now(),
            'two_factor_recovery_codes' => array_map(fn ($c) => $this->hashRecoveryCode($c), $codes),
        ])->save();

        return $codes;
    }

    public function disable(User $user): void
    {
        $user->forceFill([
            'two_factor_secret' => null,
            'two_factor_recovery_codes' => null,
            'two_factor_confirmed_at' => null,
        ])->save();
    }

    /** @return list<string> */
    public function regenerateRecoveryCodes(User $user): array
    {
        if (! $user->hasTwoFactorEnabled()) {
            throw new BusinessRuleException('A verificação em duas etapas não está ativada.', 'two_factor_not_enabled', 409);
        }

        $codes = $this->makeRecoveryCodes();
        $user->forceFill(['two_factor_recovery_codes' => array_map(fn ($c) => $this->hashRecoveryCode($c), $codes)])->save();

        return $codes;
    }

    /** Código TOTP com tolerância de 1 janela e proteção contra reuso. */
    public function verifyTotp(User $user, string $code): bool
    {
        $code = preg_replace('/\D/', '', $code) ?? '';
        if (strlen($code) !== 6 || ! $user->two_factor_secret) {
            return false;
        }

        $cacheKey = "2fa-last-timestamp:{$user->id}";
        $last = Cache::get($cacheKey);
        $timestamp = $this->google2fa->verifyKeyNewer($user->two_factor_secret, $code, $last, 1);

        if ($timestamp === false) {
            return false;
        }

        Cache::put($cacheKey, $timestamp === true ? $this->google2fa->getTimestamp() : $timestamp, now()->addMinutes(5));

        return true;
    }

    /** Consome um código de recuperação (uso único). */
    public function useRecoveryCode(User $user, string $code): bool
    {
        $hash = $this->hashRecoveryCode($code);
        $codes = $user->two_factor_recovery_codes ?? [];
        $index = array_search($hash, $codes, true);

        if ($index === false) {
            return false;
        }

        unset($codes[$index]);
        $user->forceFill(['two_factor_recovery_codes' => array_values($codes)])->save();

        return true;
    }

    /** @return list<string> */
    private function makeRecoveryCodes(): array
    {
        $codes = [];
        for ($i = 0; $i < config('ecomap.two_factor.recovery_codes'); $i++) {
            $codes[] = Str::upper(Str::random(5)).'-'.Str::upper(Str::random(5));
        }

        return $codes;
    }

    private function hashRecoveryCode(string $code): string
    {
        return hash('sha256', Str::upper(trim($code)));
    }
}
