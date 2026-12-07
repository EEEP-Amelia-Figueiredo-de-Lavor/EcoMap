<?php

namespace App\Services\Auth;

use App\Enums\ConsentType;
use App\Enums\LegalDocument;
use App\Enums\VerificationPurpose;
use App\Exceptions\BusinessRuleException;
use App\Mail\SecurityNoticeMail;
use App\Models\AdminActivityLog;
use App\Models\User;
use App\Services\AdminActivityLogger;
use App\Services\SettingsService;
use App\Services\VerificationCodeService;
use App\Support\Cpf;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Str;

class AuthService
{
    public const INVALID_CREDENTIALS = 'E-mail/CPF ou senha incorretos.';

    public function __construct(
        private readonly LoginThrottle $throttle,
        private readonly TokenService $tokens,
        private readonly TwoFactorService $twoFactor,
        private readonly VerificationCodeService $codes,
        private readonly SettingsService $settings,
        private readonly AdminActivityLogger $audit,
    ) {}

    /**
     * Cadastro de cidadão com consentimentos (versões registradas) e envio do
     * código de verificação de e-mail.
     *
     * @param  array{name: string, email: string, cpf?: ?string, phone?: ?string, password: string, communications?: bool, device_name: string}  $data
     * @return array{user: User, token: string}
     */
    public function register(array $data, ?string $ip): array
    {
        $user = DB::transaction(function () use ($data, $ip) {
            $user = new User([
                'name' => trim($data['name']),
                'email' => mb_strtolower(trim($data['email'])),
                'phone' => $data['phone'] ?? null,
                'password' => $data['password'],
            ]);
            if (! empty($data['cpf'])) {
                $user->forceFill([
                    'cpf_encrypted' => Cpf::normalize($data['cpf']),
                    'cpf_hash' => Cpf::hash($data['cpf']),
                ]);
            }
            $user->save();

            foreach ([LegalDocument::TermsOfUse, LegalDocument::PrivacyPolicy] as $document) {
                $user->consents()->create([
                    'consent_type' => $document->consentType(),
                    'document_version' => $this->settings->legal($document)['version'],
                    'granted_at' => now(),
                    'ip_address' => $ip,
                ]);
            }

            if (! empty($data['communications'])) {
                $user->consents()->create([
                    'consent_type' => ConsentType::Communications,
                    'document_version' => $this->settings->legal(LegalDocument::PrivacyPolicy)['version'],
                    'granted_at' => now(),
                    'ip_address' => $ip,
                ]);
            }

            return $user;
        });

        $this->codes->send($user, VerificationPurpose::EmailVerification, silent: true);

        return ['user' => $user, 'token' => $this->tokens->issue($user, $data['device_name'])];
    }

    public function findByIdentifier(string $identifier): ?User
    {
        $identifier = trim($identifier);

        if (Cpf::looksLikeCpf($identifier)) {
            return Cpf::isValid($identifier)
                ? User::query()->where('cpf_hash', Cpf::hash($identifier))->first()
                : null;
        }

        return User::query()->where('email', mb_strtolower($identifier))->first();
    }

    /**
     * Primeira etapa do login. Devolve o token de acesso ou, para quem tem 2FA,
     * um desafio de uso único válido por 5 minutos.
     *
     * @return array{token?: string, user?: User, two_factor_required: bool, challenge?: string, expires_in?: int}
     */
    public function login(string $identifier, string $password, string $deviceName, string $ip, ?string $userAgent): array
    {
        $this->throttle->ensureNotThrottled($identifier, $ip);

        $user = $this->findByIdentifier($identifier);

        // Bloqueio por conta (vale para qualquer IP). Sem conta, pelo identificador,
        // para a resposta ser igual e não revelar quem está cadastrado.
        $this->throttle->ensureAccountNotLocked($user ?? $identifier);

        if (! $user || ! Hash::check($password, $user->password)) {
            $this->throttle->hit($identifier, $ip);
            if ($user) {
                $this->throttle->recordFailedAttempt($user, $deviceName, $ip, $userAgent);
                $this->registerFailure($user, 'auth.login_failed', ['step' => 'password']);
            } else {
                $this->throttle->recordAccountFailure($identifier);
            }
            // Atenua ataques de tempo quando o usuário não existe.
            if (! $user) {
                Hash::check($password, '$2y$12$'.str_repeat('a', 53));
            }

            throw new BusinessRuleException(self::INVALID_CREDENTIALS, 'invalid_credentials');
        }

        $this->throttle->clear($identifier, $ip);

        if (! $user->isActive()) {
            throw new BusinessRuleException('Sua conta está suspensa. Fale com a equipe do EcoMap.', 'account_suspended', 403);
        }

        if ($user->hasTwoFactorEnabled()) {
            $challenge = Str::random(64);
            Cache::put($this->challengeKey($challenge), [
                'user_id' => $user->id,
                'device_name' => $deviceName,
                'attempts' => 0,
            ], now()->addMinutes(config('ecomap.auth.challenge_ttl_minutes')));

            return [
                'two_factor_required' => true,
                'challenge' => $challenge,
                'expires_in' => config('ecomap.auth.challenge_ttl_minutes') * 60,
            ];
        }

        return $this->completeLogin($user, $deviceName, $ip, $userAgent);
    }

    /**
     * Segunda etapa: código do aplicativo autenticador ou código de recuperação.
     *
     * @return array{token: string, user: User, two_factor_required: bool}
     */
    public function twoFactorChallenge(string $challenge, ?string $code, ?string $recoveryCode, string $ip, ?string $userAgent): array
    {
        $key = $this->challengeKey($challenge);
        $payload = Cache::get($key);

        if (! is_array($payload)) {
            throw new BusinessRuleException('O tempo para digitar o código acabou. Entre de novo.', 'challenge_expired', 422);
        }

        $user = User::query()->find($payload['user_id']);
        if (! $user || ! $user->isActive()) {
            Cache::forget($key);
            throw new BusinessRuleException('O tempo para digitar o código acabou. Entre de novo.', 'challenge_expired', 422);
        }

        $this->throttle->ensureAccountNotLocked($user);

        $valid = $recoveryCode
            ? $this->twoFactor->useRecoveryCode($user, $recoveryCode)
            : $this->twoFactor->verifyTotp($user, (string) $code);

        if (! $valid) {
            $payload['attempts']++;
            $this->throttle->recordFailedAttempt($user, $payload['device_name'] ?? null, $ip, $userAgent);
            $locked = $this->registerFailure($user, 'auth.two_factor_failed', ['step' => $recoveryCode ? 'recovery_code' : 'totp']);

            if ($locked || $payload['attempts'] >= config('ecomap.auth.lockout_attempts')) {
                Cache::forget($key);
                LoginThrottle::throwLocked();
            }

            Cache::put($key, $payload, now()->addMinutes(config('ecomap.auth.challenge_ttl_minutes')));
            throw new BusinessRuleException('Código incorreto. Confira e tente de novo.', 'two_factor_invalid_code');
        }

        Cache::forget($key);

        if ($recoveryCode && $user->isAdmin()) {
            $this->audit->log($user, 'auth.recovery_code_used', $user);
        }

        return $this->completeLogin($user, $payload['device_name'], $ip, $userAgent);
    }

    /** @return array{token: string, user: User, two_factor_required: bool} */
    private function completeLogin(User $user, string $deviceName, string $ip, ?string $userAgent): array
    {
        $this->throttle->clearAccountFailures($user);

        if ($user->isAdmin()) {
            $this->alertIfNewDevice($user, $deviceName, $ip);
            $this->audit->log($user, 'auth.login_succeeded', $user, ['device_name' => $deviceName]);
        }

        return [
            'two_factor_required' => false,
            'token' => $this->tokens->issue($user, $deviceName),
            'user' => $user->fresh(),
        ];
    }

    /**
     * Registra o erro na conta; administradores também vão para a auditoria.
     * Devolve true quando a conta foi bloqueada nesta tentativa.
     */
    private function registerFailure(User $user, string $action, array $context): bool
    {
        if ($user->isAdmin()) {
            $this->audit->log($user, $action, $user, $context);
        }
        $locked = $this->throttle->recordAccountFailure($user);
        if ($locked && $user->isAdmin()) {
            $this->audit->log($user, 'auth.account_locked', $user, ['minutes' => config('ecomap.auth.lockout_minutes')]);
        }

        return $locked;
    }

    /** Alerta por e-mail em login de administrador a partir de aparelho ou IP novo. */
    private function alertIfNewDevice(User $user, string $deviceName, string $ip): void
    {
        $previous = AdminActivityLog::query()
            ->where('user_id', $user->id)
            ->where('action', 'auth.login_succeeded')
            ->get(['ip_address', 'changes']);

        if ($previous->isEmpty()) {
            return;
        }

        $knownIp = $previous->contains(fn ($log) => $log->ip_address === $ip);
        $knownDevice = $previous->contains(fn ($log) => ($log->changes['device_name'] ?? null) === $deviceName);

        if ($knownIp && $knownDevice) {
            return;
        }

        $when = now()->setTimezone(config('ecomap.display_timezone'))->format('d/m/Y \à\s H:i');
        Mail::to($user->email)->queue(new SecurityNoticeMail('Novo acesso à sua conta de administrador do EcoMap', $user->name, [
            "Sua conta de administrador foi acessada em {$when} (horário de Brasília) a partir do aparelho \"{$deviceName}\".",
            'Avisamos sempre que um aparelho novo entra em uma conta com acesso à área administrativa. Se foi você, não precisa fazer nada.',
        ], 'Não reconhece este acesso? Troque sua senha agora e desconecte os aparelhos em Perfil > Segurança.'));
    }

    private function challengeKey(string $challenge): string
    {
        return 'login-challenge:'.hash('sha256', $challenge);
    }
}
