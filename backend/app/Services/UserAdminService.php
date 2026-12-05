<?php

namespace App\Services;

use App\Enums\UserStatus;
use App\Exceptions\BusinessRuleException;
use App\Models\User;
use App\Services\Auth\TokenService;
use Illuminate\Support\Facades\DB;

class UserAdminService
{
    public function __construct(
        private readonly TokenService $tokens,
        private readonly RoleService $roles,
        private readonly AdminActivityLogger $audit,
    ) {}

    public function suspend(User $admin, User $target, string $reason): void
    {
        if ($admin->is($target)) {
            throw new BusinessRuleException('Você não pode suspender a sua própria conta.', 'self_action', 403);
        }
        if ($target->status === UserStatus::Suspended) {
            throw new BusinessRuleException('Este usuário já está suspenso.', 'already_suspended', 409);
        }
        $this->roles->ensureNotLastSystemAdmin($target, 'O último super administrador não pode ser suspenso.');

        DB::transaction(function () use ($target) {
            $target->forceFill(['status' => UserStatus::Suspended])->save();
            $this->tokens->revokeAll($target);
        });

        $this->audit->log($admin, 'user.suspended', $target, ['status' => ['old' => 'active', 'new' => 'suspended'], 'reason' => $reason]);
    }

    public function reactivate(User $admin, User $target, string $reason): void
    {
        if ($target->status === UserStatus::Active) {
            throw new BusinessRuleException('Este usuário já está ativo.', 'already_active', 409);
        }

        $target->forceFill(['status' => UserStatus::Active])->save();
        $this->audit->log($admin, 'user.reactivated', $target, ['status' => ['old' => 'suspended', 'new' => 'active'], 'reason' => $reason]);
    }

    public function disconnectDevices(User $admin, User $target): int
    {
        $count = $target->tokens()->count();
        $this->tokens->revokeAll($target);
        $this->audit->log($admin, 'user.devices_disconnected', $target, ['devices' => $count]);

        return $count;
    }
}
