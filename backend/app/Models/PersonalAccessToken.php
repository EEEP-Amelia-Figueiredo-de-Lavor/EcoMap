<?php

namespace App\Models;

use App\Models\Concerns\HasUuid;
use Laravel\Sanctum\PersonalAccessToken as SanctumPersonalAccessToken;

/**
 * Token Sanctum com identificador público (uuid), para listar e encerrar
 * aparelhos conectados sem expor o id interno.
 */
class PersonalAccessToken extends SanctumPersonalAccessToken
{
    use HasUuid;

    protected function casts(): array
    {
        return [
            'abilities' => 'json',
            'last_used_at' => 'datetime',
            'expires_at' => 'datetime',
        ];
    }
}
