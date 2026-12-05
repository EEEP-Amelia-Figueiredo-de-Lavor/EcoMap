<?php

namespace App\Services\Auth;

use App\Exceptions\BusinessRuleException;
use App\Models\User;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\RateLimiter;

/**
 * Limites de tentativas de login:
 * - 5 por minuto por identificador + IP, com bloqueio progressivo (1, 2, 4 … até 60 min);
 * - conta de administrador bloqueada por 15 minutos após 5 erros (senha ou código).
 */
class LoginThrottle
{
    public function ensureNotThrottled(string $identifier, string $ip): void
    {
        $key = $this->key($identifier, $ip);
        $blockedUntil = Cache::get("{$key}:blocked_until");

        if ($blockedUntil && $blockedUntil > now()->timestamp) {
            $this->throwThrottled($blockedUntil - now()->timestamp);
        }

        if (RateLimiter::tooManyAttempts($key, config('ecomap.auth.login_attempts_per_minute'))) {
            $this->throwThrottled(RateLimiter::availableIn($key));
        }
    }

    public function hit(string $identifier, string $ip): void
    {
        $key = $this->key($identifier, $ip);
        RateLimiter::hit($key, 60);

        if (RateLimiter::tooManyAttempts($key, config('ecomap.auth.login_attempts_per_minute'))) {
            $blocks = (int) Cache::get("{$key}:blocks", 0) + 1;
            Cache::put("{$key}:blocks", $blocks, now()->addDay());
            $seconds = min(3600, 60 * (2 ** ($blocks - 1)));
            Cache::put("{$key}:blocked_until", now()->timestamp + $seconds, now()->addSeconds($seconds));
            RateLimiter::clear($key);
        }
    }

    public function clear(string $identifier, string $ip): void
    {
        $key = $this->key($identifier, $ip);
        RateLimiter::clear($key);
        Cache::forget("{$key}:blocks");
        Cache::forget("{$key}:blocked_until");
    }

    public function isAccountLocked(User $user): bool
    {
        $until = Cache::get("account-locked:{$user->id}");

        return $until && $until > now()->timestamp;
    }

    public function ensureAccountNotLocked(User $user): void
    {
        if ($this->isAccountLocked($user)) {
            throw new BusinessRuleException('Acesso bloqueado por 15 minutos por excesso de tentativas.', 'account_locked', 429);
        }
    }

    /** Registra um erro na conta. Devolve true quando a conta acabou de ser bloqueada. */
    public function recordAccountFailure(User $user): bool
    {
        $key = "account-failures:{$user->id}";
        $minutes = config('ecomap.auth.lockout_minutes');
        $failures = (int) Cache::get($key, 0) + 1;
        Cache::put($key, $failures, now()->addMinutes($minutes));

        if ($failures >= config('ecomap.auth.lockout_attempts')) {
            Cache::put("account-locked:{$user->id}", now()->addMinutes($minutes)->timestamp, now()->addMinutes($minutes));
            Cache::forget($key);

            return true;
        }

        return false;
    }

    public function clearAccountFailures(User $user): void
    {
        Cache::forget("account-failures:{$user->id}");
    }

    private function key(string $identifier, string $ip): string
    {
        return 'login:'.sha1(mb_strtolower(trim($identifier)).'|'.$ip);
    }

    private function throwThrottled(int $seconds): never
    {
        $minutes = max(1, (int) ceil($seconds / 60));

        throw new BusinessRuleException(
            $minutes === 1 ? 'Muitas tentativas. Tente de novo em 1 minuto.' : "Muitas tentativas. Tente de novo em {$minutes} minutos.",
            'too_many_attempts', 429, ['retry_after' => $seconds],
        );
    }
}
