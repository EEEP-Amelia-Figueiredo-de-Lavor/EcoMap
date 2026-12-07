<?php

namespace App\Services;

use App\Enums\CollectionPointStatus;
use App\Enums\ConsentType;
use App\Enums\LegalDocument;
use App\Enums\RejectionReason;
use App\Enums\VerificationPurpose;
use App\Exceptions\BusinessRuleException;
use App\Mail\SecurityNoticeMail;
use App\Models\CollectionPoint;
use App\Models\User;
use App\Models\UserConsent;
use App\Services\Auth\LoginThrottle;
use App\Services\Auth\TokenService;
use App\Support\Cpf;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;
use Laravel\Sanctum\PersonalAccessToken;

class AccountService
{
    public function __construct(
        private readonly TokenService $tokens,
        private readonly VerificationCodeService $codes,
        private readonly SettingsService $settings,
        private readonly RoleService $roles,
        private readonly AdminActivityLogger $audit,
        private readonly LoginThrottle $throttle,
    ) {}

    /**
     * Edição dos próprios dados. Trocar o e-mail exige a senha atual, avisa o
     * endereço antigo e pede nova verificação do novo.
     *
     * @param  array{name?: string, email?: string, phone?: ?string, cpf?: ?string, current_password?: string}  $data
     */
    public function updateProfile(User $user, array $data): User
    {
        $currentPassword = $data['current_password'] ?? null;
        unset($data['current_password']);

        $emailChanged = isset($data['email']) && mb_strtolower(trim($data['email'])) !== $user->email;
        $oldEmail = $user->email;

        if ($emailChanged && ($currentPassword === null || ! Hash::check($currentPassword, $user->password))) {
            throw ValidationException::withMessages(['current_password' => 'Senha incorreta.']);
        }

        if (isset($data['name'])) {
            $user->name = trim($data['name']);
        }
        if (array_key_exists('phone', $data)) {
            $user->phone = $data['phone'] ?: null;
        }
        if ($emailChanged) {
            $user->email = mb_strtolower(trim($data['email']));
            $user->email_verified_at = null;
        }
        if (array_key_exists('cpf', $data)) {
            $user->forceFill($data['cpf']
                ? ['cpf_encrypted' => Cpf::normalize($data['cpf']), 'cpf_hash' => Cpf::hash($data['cpf'])]
                : ['cpf_encrypted' => null, 'cpf_hash' => null]);
        }

        $user->save();

        if ($emailChanged) {
            $this->codes->send($user, VerificationPurpose::EmailVerification, silent: true);
            $this->notifyEmailChanged($user, $oldEmail);
        }
        if ($user->isAdmin()) {
            $this->audit->log($user, 'account.profile_updated', $user, ['fields' => array_keys($data)]);
        }

        return $user;
    }

    /** Aviso para o endereço antigo: se a troca não foi da pessoa, ela fica sabendo. */
    private function notifyEmailChanged(User $user, string $oldEmail): void
    {
        $when = now()->setTimezone(config('ecomap.display_timezone'))->format('d/m/Y \à\s H:i');
        $masked = $this->maskEmail($user->email);

        Mail::to($oldEmail)->queue(new SecurityNoticeMail('O e-mail da sua conta do EcoMap foi alterado', $user->name, [
            "Em {$when} (horário de Brasília), o e-mail da sua conta do EcoMap foi trocado deste endereço para {$masked}.",
            'A troca só é aceita com a senha da conta. Se foi você, não precisa fazer nada: este endereço deixa de receber os avisos da conta.',
        ], 'Não reconhece esta troca? Responda este e-mail ou procure o suporte da EcoTech o quanto antes para recuperar a sua conta.'));
    }

    private function maskEmail(string $email): string
    {
        [$local, $domain] = array_pad(explode('@', $email, 2), 2, '');

        return mb_substr($local, 0, 2).str_repeat('*', max(mb_strlen($local) - 2, 1)).'@'.$domain;
    }

    public function verifyEmail(User $user, string $code): void
    {
        if ($user->hasVerifiedEmail()) {
            return;
        }
        $this->codes->consume($user, VerificationPurpose::EmailVerification, $code);
        $user->forceFill(['email_verified_at' => now()])->save();
    }

    /** Troca de senha: revoga todos os outros aparelhos. */
    public function changePassword(User $user, string $current, string $new): void
    {
        if (! Hash::check($current, $user->password)) {
            throw new BusinessRuleException('Senha atual incorreta.', 'invalid_password', 422, ['errors' => ['current_password' => ['Senha atual incorreta.']]]);
        }
        if (Hash::check($new, $user->password)) {
            throw new BusinessRuleException('A nova senha precisa ser diferente da atual.', 'password_reused', 422, ['errors' => ['password' => ['A nova senha precisa ser diferente da atual.']]]);
        }

        $token = $user->currentAccessToken();
        DB::transaction(function () use ($user, $new, $token) {
            $user->forceFill(['password' => $new, 'must_change_password' => false])->save();
            $this->tokens->revokeAll($user, $token instanceof PersonalAccessToken ? $token->id : null);
        });

        if ($user->isAdmin()) {
            $this->audit->log($user, 'auth.password_changed', $user);
        }
    }

    /** Pede o código de redefinição. Nunca revela se a conta existe. */
    public function requestPasswordReset(?User $user): void
    {
        if ($user && $user->isActive()) {
            $this->codes->send($user, VerificationPurpose::PasswordReset, silent: true);
        }
    }

    public function resetPassword(?User $user, string $code, string $password): void
    {
        if (! $user || ! $user->isActive()) {
            throw new BusinessRuleException('Este código não é mais válido. Peça um novo.', 'code_invalid');
        }

        $this->codes->consume($user, VerificationPurpose::PasswordReset, $code);

        DB::transaction(function () use ($user, $password) {
            $user->forceFill(['password' => $password, 'must_change_password' => false])->save();
            // Quem redefine a senha também comprova a posse do e-mail.
            if (! $user->hasVerifiedEmail()) {
                $user->forceFill(['email_verified_at' => now()])->save();
            }
            $this->tokens->revokeAll($user);
        });

        // Quem comprovou a posse do e-mail e trocou a senha não fica preso no bloqueio.
        $this->throttle->unlockAccount($user);

        if ($user->isAdmin()) {
            $this->audit->log($user, 'auth.password_reset', $user);
        }
    }

    /**
     * Pede o código de desbloqueio. Só envia se a conta existir, estiver ativa e
     * bloqueada; a resposta da API é sempre a mesma, para não revelar nada.
     */
    public function requestAccountUnlock(?User $user): void
    {
        if (! $user || ! $user->isActive() || ! $this->throttle->isAccountLocked($user)) {
            return;
        }

        $this->codes->send($user, VerificationPurpose::AccountUnlock, silent: true, attempts: $this->throttle->failedAttempts($user));
    }

    /**
     * Desbloqueia com o código do e-mail e devolve as tentativas que causaram o
     * bloqueio, para o dono conferir se foi ele.
     *
     * @return list<array{device_name: ?string, ip: string, user_agent: ?string, at: string}>
     */
    public function unlockAccount(?User $user, string $code, string $identifier, string $ip): array
    {
        if (! $user || ! $user->isActive()) {
            throw new BusinessRuleException('Este código não é mais válido. Peça um novo.', 'code_invalid');
        }

        $this->codes->consume($user, VerificationPurpose::AccountUnlock, $code);

        $attempts = $this->throttle->failedAttempts($user);
        $this->throttle->unlockAccount($user);
        $this->throttle->forgetFailedAttempts($user);
        $this->throttle->clear($identifier, $ip);

        if ($user->isAdmin()) {
            $this->audit->log($user, 'auth.account_unlocked', $user, ['attempts' => count($attempts)]);
        }

        return $attempts;
    }

    /**
     * Revoga ou concede novamente um consentimento opcional (o termo e a
     * política não podem ser revogados pelo app).
     */
    public function setConsent(User $user, ConsentType $type, bool $granted, ?string $ip): void
    {
        if (! $type->isOptional()) {
            throw new BusinessRuleException('Este consentimento é obrigatório para usar o EcoMap. Para revogá-lo, exclua sua conta.', 'consent_required');
        }

        $active = $user->consents()->where('consent_type', $type)->whereNull('revoked_at')->latest('granted_at')->first();

        if ($granted && ! $active) {
            $user->consents()->create([
                'consent_type' => $type,
                'document_version' => $this->settings->legal(LegalDocument::PrivacyPolicy)['version'],
                'granted_at' => now(),
                'ip_address' => $ip,
            ]);
        } elseif (! $granted && $active) {
            $user->consents()->where('consent_type', $type)->whereNull('revoked_at')->update(['revoked_at' => now()]);
        }
    }

    /**
     * Exclusão de conta (LGPD): anonimiza dados pessoais, apaga CPF e 2FA,
     * invalida a senha, remove o perfil, revoga tokens e recusa as sugestões
     * pendentes. Os consentimentos ficam como prova.
     */
    public function deleteAccount(User $user, string $password): void
    {
        if (! Hash::check($password, $user->password)) {
            throw new BusinessRuleException('Senha incorreta.', 'invalid_password', 422, ['errors' => ['password' => ['Senha incorreta.']]]);
        }
        $this->roles->ensureNotLastSystemAdmin($user, 'O último super administrador não pode excluir a conta.');

        DB::transaction(function () use ($user) {
            // Registro do pedido de exclusão (antes da anonimização, na mesma transação).
            // Para cidadãos, o autor não é registrado: o log é administrativo.
            $wasAdmin = $user->isAdmin();
            $this->audit->log($wasAdmin ? $user : null, 'user.account_deleted', $user, ['was_admin' => $wasAdmin]);

            $pending = CollectionPoint::query()
                ->where('submitted_by_user_id', $user->id)
                ->where('status', CollectionPointStatus::Pending)
                ->lockForUpdate()
                ->get();

            foreach ($pending as $point) {
                $point->status = CollectionPointStatus::Rejected;
                $point->reviewed_at = now();
                $point->save();
                $point->reviews()->create([
                    // Recusa automática: o próprio titular encerrou a sugestão ao excluir a conta.
                    'reviewer_user_id' => $user->id,
                    'previous_status' => CollectionPointStatus::Pending,
                    'new_status' => CollectionPointStatus::Rejected,
                    'reason_code' => RejectionReason::Other,
                    'comment' => 'Sugestão cancelada porque a conta foi excluída.',
                ]);
            }

            CollectionPoint::query()->where('submitted_by_user_id', $user->id)->update(['submitted_by_user_id' => null]);

            $anonymous = 'excluido-'.hash('sha256', $user->uuid.Str::random(16));
            $user->forceFill([
                'name' => 'Conta excluída',
                'email' => substr($anonymous, 0, 60).'@anonimizado.invalid',
                'phone' => null,
                'cpf_encrypted' => null,
                'cpf_hash' => null,
                'two_factor_secret' => null,
                'two_factor_recovery_codes' => null,
                'two_factor_confirmed_at' => null,
                'password' => Str::random(64),
                'role_id' => null,
                'must_change_password' => false,
            ])->save();

            $this->tokens->revokeAll($user);
            $user->delete();
        });

    }

    /** Consentimentos registrados do titular (o mais recente por tipo). */
    public function consents(User $user): array
    {
        return $user->consents()->orderBy('granted_at')->get()
            ->groupBy(fn (UserConsent $c) => $c->consent_type->value)
            ->map(fn ($items) => $items->last())
            ->values()
            ->all();
    }
}
