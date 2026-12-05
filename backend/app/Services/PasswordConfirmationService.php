<?php

namespace App\Services;

use App\Exceptions\BusinessRuleException;
use App\Models\User;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Hash;
use Laravel\Sanctum\PersonalAccessToken;

/**
 * Reautenticação para ações sensíveis: a senha precisa ter sido confirmada
 * neste aparelho (token) nos últimos 10 minutos.
 */
class PasswordConfirmationService
{
    public function confirm(User $user, string $password): void
    {
        if (! Hash::check($password, $user->password)) {
            throw new BusinessRuleException('Senha incorreta.', 'invalid_password');
        }

        $token = $user->currentAccessToken();
        if ($token instanceof PersonalAccessToken) {
            Cache::put($this->key($token->id), now()->timestamp, now()->addMinutes(config('ecomap.auth.password_confirmation_minutes')));
        }
    }

    public function isRecentlyConfirmed(User $user): bool
    {
        $token = $user->currentAccessToken();

        return $token instanceof PersonalAccessToken && Cache::has($this->key($token->id));
    }

    public function ensureRecentlyConfirmed(User $user): void
    {
        if (! $this->isRecentlyConfirmed($user)) {
            throw new BusinessRuleException('Confirme sua senha para continuar.', 'password_confirmation_required', 423);
        }
    }

    private function key(int $tokenId): string
    {
        return "password-confirmed:{$tokenId}";
    }
}
