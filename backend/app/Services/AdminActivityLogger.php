<?php

namespace App\Services;

use App\Models\AdminActivityLog;
use App\Models\User;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Http\Request;
use Illuminate\Support\Str;

/**
 * Grava a auditoria administrativa. Remove campos sensíveis (senhas, tokens,
 * segredos do 2FA, códigos, CPF) antes de gravar.
 */
class AdminActivityLogger
{
    private const SENSITIVE = [
        'password', 'current_password', 'password_confirmation', 'token', 'secret',
        'two_factor_secret', 'two_factor_recovery_codes', 'recovery_codes', 'code',
        'cpf', 'cpf_encrypted', 'cpf_hash', 'challenge',
    ];

    public function __construct(private readonly Request $request) {}

    /**
     * @param  array<string, mixed>|null  $changes
     */
    public function log(?User $actor, string $action, Model|string|null $entity = null, ?array $changes = null, ?int $entityId = null): AdminActivityLog
    {
        $entityType = $entity instanceof Model ? $entity->getTable() : $entity;
        $entityId ??= $entity instanceof Model ? $entity->getKey() : null;

        return AdminActivityLog::query()->create([
            'user_id' => $actor?->id,
            'user_email_snapshot' => $actor?->email,
            'action' => $action,
            'entity_type' => $entityType,
            'entity_id' => is_numeric($entityId) ? (int) $entityId : null,
            'changes' => $changes === null ? null : $this->sanitize($changes),
            'ip_address' => $this->request->ip(),
            'user_agent' => Str::limit((string) $this->request->userAgent(), 250, ''),
        ]);
    }

    /**
     * @param  array<array-key, mixed>  $data
     * @return array<array-key, mixed>
     */
    public function sanitize(array $data): array
    {
        $clean = [];
        foreach ($data as $key => $value) {
            if (is_string($key) && in_array(strtolower($key), self::SENSITIVE, true)) {
                continue;
            }
            $clean[$key] = is_array($value) ? $this->sanitize($value) : $value;
        }

        return $clean;
    }

    /**
     * Diferença entre dois conjuntos de atributos, no formato {campo: {old, new}}.
     *
     * @param  array<string, mixed>  $before
     * @param  array<string, mixed>  $after
     * @return array<string, array{old: mixed, new: mixed}>
     */
    public static function diff(array $before, array $after): array
    {
        $diff = [];
        foreach ($after as $key => $new) {
            $old = $before[$key] ?? null;
            if ($old != $new) {
                $diff[$key] = ['old' => $old, 'new' => $new];
            }
        }

        return $diff;
    }
}
