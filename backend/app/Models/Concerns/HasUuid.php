<?php

namespace App\Models\Concerns;

use Illuminate\Support\Str;

/**
 * Identificador público (uuid). A API nunca expõe o id interno.
 */
trait HasUuid
{
    public static function bootHasUuid(): void
    {
        static::creating(function ($model) {
            if (empty($model->uuid)) {
                $model->uuid = (string) Str::uuid();
            }
        });
    }

    public function getRouteKeyName(): string
    {
        return 'uuid';
    }
}
