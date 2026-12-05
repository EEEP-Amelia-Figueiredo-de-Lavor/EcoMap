<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class AppSetting extends Model
{
    public const CREATED_AT = null;

    protected $primaryKey = 'setting_key';

    public $incrementing = false;

    protected $keyType = 'string';

    protected $fillable = ['setting_key', 'value', 'group', 'updated_by_user_id'];

    protected function casts(): array
    {
        return ['value' => 'json'];
    }
}
