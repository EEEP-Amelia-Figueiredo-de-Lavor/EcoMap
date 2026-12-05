<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

/** Auditoria append-only (sem FK). Gravada só pelo AdminActivityLogger. */
class AdminActivityLog extends Model
{
    public const UPDATED_AT = null;

    protected $fillable = [
        'user_id', 'user_email_snapshot', 'action', 'entity_type', 'entity_id',
        'changes', 'ip_address', 'user_agent',
    ];

    protected function casts(): array
    {
        return ['changes' => 'array'];
    }
}
