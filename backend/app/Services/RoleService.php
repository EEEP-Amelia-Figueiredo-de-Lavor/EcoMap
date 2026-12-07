<?php

namespace App\Services;

use App\Enums\UserStatus;
use App\Exceptions\BusinessRuleException;
use App\Mail\SecurityNoticeMail;
use App\Models\Permission;
use App\Models\Role;
use App\Models\User;
use App\Services\Auth\TokenService;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Mail;

/**
 * Perfis administrativos: dar e remover perfil, editar permissões e as
 * proteções do último usuário com perfil de sistema.
 */
class RoleService
{
    public function __construct(
        private readonly TokenService $tokens,
        private readonly AdminActivityLogger $audit,
    ) {}

    /** Indica se o usuário é o último ativo com perfil is_system. */
    public function isLastSystemAdmin(User $user): bool
    {
        if (! $user->isAdmin() || ! $user->role?->is_system) {
            return false;
        }

        $others = User::query()
            ->whereKeyNot($user->id)
            ->where('status', UserStatus::Active)
            ->whereHas('role', fn ($q) => $q->where('is_system', true))
            ->count();

        return $others === 0;
    }

    public function ensureNotLastSystemAdmin(User $user, string $message): void
    {
        if ($this->isLastSystemAdmin($user)) {
            throw new BusinessRuleException($message, 'last_system_admin', 409);
        }
    }

    public function grant(User $actor, User $target, Role $role): void
    {
        if ($actor->is($target)) {
            throw new BusinessRuleException('Você não pode alterar o seu próprio perfil.', 'self_role_change', 403);
        }
        if (! $target->isActive() || ! $target->hasVerifiedEmail() || $target->trashed()) {
            throw new BusinessRuleException('O perfil só pode ser dado a um usuário ativo e com e-mail verificado.', 'user_not_eligible');
        }
        if ($target->role_id === $role->id) {
            throw new BusinessRuleException('Este usuário já tem este perfil.', 'role_unchanged', 409);
        }
        if ($target->isAdmin() && $target->role?->is_system && ! $role->is_system) {
            $this->ensureNotLastSystemAdmin($target, 'O último super administrador não pode perder o perfil.');
        }

        $previous = $target->role?->name;

        DB::transaction(function () use ($target, $role) {
            $target->forceFill(['role_id' => $role->id, 'must_change_password' => true])->save();
            $this->tokens->revokeAll($target);
        });
        $target->flushPermissionCache();

        $this->audit->log($actor, 'user.role_granted', $target, ['role' => ['old' => $previous, 'new' => $role->name]]);

        Mail::to($target->email)->queue(new SecurityNoticeMail('Você recebeu um perfil administrativo no EcoMap', $target->name, [
            "Você recebeu o perfil \"{$role->name}\" na área administrativa do EcoMap.",
            'No próximo acesso, o app vai pedir uma nova senha (12 caracteres ou mais) e a configuração da verificação em duas etapas, para proteger os dados que você vai administrar.',
        ], 'Não esperava esta mudança? Fale com a equipe EcoTech antes de entrar no app.'));
    }

    public function revoke(User $actor, User $target): void
    {
        if ($actor->is($target)) {
            throw new BusinessRuleException('Você não pode alterar o seu próprio perfil.', 'self_role_change', 403);
        }
        if (! $target->isAdmin()) {
            throw new BusinessRuleException('Este usuário não tem perfil administrativo.', 'not_admin', 409);
        }
        $this->ensureNotLastSystemAdmin($target, 'O último super administrador não pode perder o perfil.');

        $previous = $target->role?->name;

        DB::transaction(function () use ($target) {
            $target->forceFill(['role_id' => null, 'must_change_password' => false])->save();
            $this->tokens->revokeAll($target);
        });
        $target->flushPermissionCache();

        $this->audit->log($actor, 'user.role_revoked', $target, ['role' => ['old' => $previous, 'new' => null]]);
    }

    /**
     * @param  array{name: string, description?: ?string, permissions: list<string>}  $data
     */
    public function create(User $actor, array $data): Role
    {
        $role = DB::transaction(function () use ($data) {
            $role = Role::query()->create(['name' => $data['name'], 'description' => $data['description'] ?? null]);
            $role->permissions()->sync(Permission::query()->whereIn('slug', $data['permissions'])->pluck('id'));

            return $role;
        });

        $this->audit->log($actor, 'role.created', $role, ['name' => $role->name, 'permissions' => $data['permissions']]);

        return $role;
    }

    /**
     * @param  array{name?: string, description?: ?string, permissions?: list<string>}  $data
     */
    public function update(User $actor, Role $role, array $data): Role
    {
        if ($actor->role_id === $role->id) {
            throw new BusinessRuleException('Você não pode alterar as permissões do seu próprio perfil.', 'self_role_change', 403);
        }

        $before = ['name' => $role->name, 'description' => $role->description, 'permissions' => $role->permissions()->pluck('slug')->sort()->values()->all()];

        if (isset($data['permissions'])) {
            $new = collect($data['permissions'])->unique()->sort()->values()->all();
            if ($role->is_system && array_diff($before['permissions'], $new)) {
                throw new BusinessRuleException('Perfis do sistema não podem perder permissões.', 'system_role_protected', 409);
            }
        }
        if ($role->is_system && isset($data['name']) && $data['name'] !== $role->name) {
            throw new BusinessRuleException('Perfis do sistema não podem ser renomeados.', 'system_role_protected', 409);
        }

        DB::transaction(function () use ($role, $data) {
            $role->fill(array_intersect_key($data, array_flip(['name', 'description'])))->save();
            if (isset($data['permissions'])) {
                $role->permissions()->sync(Permission::query()->whereIn('slug', $data['permissions'])->pluck('id'));
            }
        });

        $after = ['name' => $role->name, 'description' => $role->description, 'permissions' => $role->permissions()->pluck('slug')->sort()->values()->all()];
        $this->audit->log($actor, 'role.updated', $role, AdminActivityLogger::diff($before, $after));

        return $role;
    }

    public function delete(User $actor, Role $role): void
    {
        if ($role->is_system) {
            throw new BusinessRuleException('Perfis do sistema não podem ser excluídos.', 'system_role_protected', 409);
        }
        if ($role->users()->exists()) {
            throw new BusinessRuleException('Remova o perfil dos administradores antes de excluí-lo.', 'role_in_use', 409);
        }

        $this->audit->log($actor, 'role.deleted', $role, ['name' => $role->name]);
        $role->delete();
    }
}
