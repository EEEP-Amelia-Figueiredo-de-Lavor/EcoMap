<?php

namespace App\Services\Auth;

use App\Exceptions\BusinessRuleException;
use App\Models\User;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\RateLimiter;

/**
 * Limites de tentativas de login:
 * - 5 por minuto por identificador + IP, com bloqueio progressivo (1, 2, 4 … até 60 min);
 * - qualquer conta bloqueada por alguns minutos após 5 erros (senha ou código), seja qual
 *   for o IP. Identificadores sem conta também "travam", para a resposta não revelar
 *   quais e-mails/CPFs estão cadastrados. O dono pode desbloquear antes com um
 *   código enviado ao e-mail, que mostra os aparelhos que erraram a senha.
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

    public function isAccountLocked(User|string $subject): bool
    {
        $until = Cache::get('account-locked:'.$this->subjectKey($subject));

        return $until && $until > now()->timestamp;
    }

    public function ensureAccountNotLocked(User|string $subject): void
    {
        if ($this->isAccountLocked($subject)) {
            self::throwLocked();
        }
    }

    public static function lockedMessage(): string
    {
        $minutes = (int) config('ecomap.auth.lockout_minutes');

        return "Conta bloqueada por {$minutes} minutos por excesso de tentativas. "
            .'Espere ou peça um código no seu e-mail para desbloquear agora.';
    }

    public static function throwLocked(): never
    {
        throw new BusinessRuleException(self::lockedMessage(), 'account_locked', 429, [
            'retry_after' => (int) config('ecomap.auth.lockout_minutes') * 60,
            'unlock_available' => true,
        ]);
    }

    /** Guarda a tentativa errada (aparelho, IP e hora) para mostrar ao dono da conta. */
    public function recordFailedAttempt(User $user, ?string $deviceName, string $ip, ?string $userAgent): void
    {
        $key = "account-attempts:{$user->id}";
        $attempts = Cache::get($key, []);
        $attempts[] = [
            'device_name' => $deviceName ? mb_substr($deviceName, 0, 120) : null,
            'ip' => $ip,
            'user_agent' => $userAgent ? mb_substr($userAgent, 0, 200) : null,
            'at' => now()->toIso8601String(),
        ];
        Cache::put($key, array_slice($attempts, -10), now()->addDay());
    }

    /** @return list<array{device_name: ?string, ip: string, user_agent: ?string, at: string}> */
    public function failedAttempts(User $user): array
    {
        return Cache::get("account-attempts:{$user->id}", []);
    }

    public function forgetFailedAttempts(User $user): void
    {
        Cache::forget("account-attempts:{$user->id}");
    }

    /**
     * Registra um erro na conta (ou no identificador, quando não há conta).
     * Devolve true quando a conta acabou de ser bloqueada.
     */
    public function recordAccountFailure(User|string $subject): bool
    {
        $subjectKey = $this->subjectKey($subject);
        $key = "account-failures:{$subjectKey}";
        $minutes = config('ecomap.auth.lockout_minutes');
        $failures = (int) Cache::get($key, 0) + 1;
        Cache::put($key, $failures, now()->addMinutes($minutes));

        if ($failures >= config('ecomap.auth.lockout_attempts')) {
            Cache::put("account-locked:{$subjectKey}", now()->addMinutes($minutes)->timestamp, now()->addMinutes($minutes));
            Cache::forget($key);

            return true;
        }

        return false;
    }

    public function clearAccountFailures(User $user): void
    {
        Cache::forget('account-failures:'.$this->subjectKey($user));
    }

    /** Libera a conta (ex.: depois de redefinir a senha pelo código do e-mail). */
    public function unlockAccount(User $user): void
    {
        $this->clearAccountFailures($user);
        Cache::forget('account-locked:'.$this->subjectKey($user));
    }

    /** Conta pelo id; identificador sem conta pelo hash do texto normalizado. */
    private function subjectKey(User|string $subject): string
    {
        return $subject instanceof User
            ? (string) $subject->id
            : 'id:'.sha1(mb_strtolower(trim($subject)));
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
