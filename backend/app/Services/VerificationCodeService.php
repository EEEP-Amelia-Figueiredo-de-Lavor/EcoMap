<?php

namespace App\Services;

use App\Enums\VerificationPurpose;
use App\Exceptions\BusinessRuleException;
use App\Mail\VerificationCodeMail;
use App\Models\User;
use App\Models\VerificationCode;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Mail;

/**
 * Códigos de 6 dígitos por e-mail: gerados com CSPRNG, guardados só com hash,
 * válidos por 15 minutos, invalidados após 5 tentativas ou ao gerar um novo.
 */
class VerificationCodeService
{
    /**
     * Gera e envia um código. Respeita o limite de reenvio (1/min e 5/h).
     *
     * @param  bool  $silent  Quando verdadeiro, o limite não gera erro (redefinição de senha não revela nada).
     * @param  list<array<string, mixed>>  $attempts  Tentativas de login mostradas no e-mail de desbloqueio.
     */
    public function send(User $user, VerificationPurpose $purpose, bool $silent = false, array $attempts = []): bool
    {
        $recent = VerificationCode::query()
            ->where('user_id', $user->id)
            ->where('purpose', $purpose)
            ->where('created_at', '>=', now()->subHour())
            ->orderByDesc('created_at')
            ->get(['created_at']);

        $limitMinute = config('ecomap.codes.resend_per_minute');
        $limitHour = config('ecomap.codes.resend_per_hour');

        $lastMinute = $recent->filter(fn ($c) => $c->created_at->gt(now()->subMinute()))->count();
        if ($lastMinute >= $limitMinute || $recent->count() >= $limitHour) {
            if ($silent) {
                return false;
            }
            $retry = $lastMinute >= $limitMinute
                ? max(1, 60 - (int) $recent->first()->created_at->diffInSeconds(now()))
                : max(60, 3600 - (int) $recent->last()->created_at->diffInSeconds(now()));

            throw new BusinessRuleException(
                $lastMinute >= $limitMinute
                    ? "Aguarde {$retry} s para pedir um novo código."
                    : 'Você pediu muitos códigos. Tente de novo mais tarde.',
                'code_resend_limited', 429, ['retry_after' => $retry],
            );
        }

        $code = str_pad((string) random_int(0, 999999), 6, '0', STR_PAD_LEFT);

        DB::transaction(function () use ($user, $purpose, $code) {
            // Gerar um novo código invalida os anteriores da mesma finalidade.
            VerificationCode::query()
                ->where('user_id', $user->id)
                ->where('purpose', $purpose)
                ->whereNull('used_at')
                ->update(['used_at' => now()]);

            $record = new VerificationCode([
                'purpose' => $purpose,
                'code_hash' => Hash::make($code),
                'expires_at' => now()->addMinutes(config('ecomap.codes.ttl_minutes')),
            ]);
            $record->user()->associate($user);
            $record->save();
        });

        Mail::to($user->email)->queue(new VerificationCodeMail($purpose, $code, $user->name, $attempts));

        return true;
    }

    /**
     * Confere e consome o código. Lança erro com a mensagem do design
     * ("Código incorreto. Você tem mais N tentativas." / "Este código expirou. Peça um novo.").
     */
    public function consume(User $user, VerificationPurpose $purpose, string $code): void
    {
        // A transação devolve o erro em vez de lançá-lo, para que a tentativa
        // errada fique gravada (lançar dentro da transação desfaria o contador).
        $error = DB::transaction(function () use ($user, $purpose, $code): ?BusinessRuleException {
            $record = VerificationCode::query()
                ->where('user_id', $user->id)
                ->where('purpose', $purpose)
                ->orderByDesc('created_at')
                ->orderByDesc('id')
                ->lockForUpdate()
                ->first();

            if ($record === null || $record->used_at !== null) {
                return new BusinessRuleException('Este código não é mais válido. Peça um novo.', 'code_invalid');
            }

            if ($record->expires_at->isPast()) {
                return new BusinessRuleException('Este código expirou. Peça um novo.', 'code_expired');
            }

            if (! Hash::check($code, $record->code_hash)) {
                $record->attempts++;
                $max = config('ecomap.codes.max_attempts');
                $remaining = $max - $record->attempts;
                if ($remaining <= 0) {
                    $record->used_at = now();
                }
                $record->save();

                if ($remaining <= 0) {
                    return new BusinessRuleException('Código incorreto. Você esgotou as tentativas; peça um novo código.', 'code_attempts_exceeded');
                }

                return new BusinessRuleException(
                    $remaining === 1 ? 'Código incorreto. Você tem mais 1 tentativa.' : "Código incorreto. Você tem mais {$remaining} tentativas.",
                    'code_incorrect', 422, ['remaining_attempts' => $remaining],
                );
            }

            $record->used_at = now();
            $record->save();

            return null;
        });

        if ($error) {
            throw $error;
        }
    }
}
