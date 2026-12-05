<?php

namespace App\Http\Requests\Admin;

use App\Http\Requests\ApiRequest;

class GrantRoleRequest extends ApiRequest
{
    public function rules(): array
    {
        return ['role_id' => ['required', 'integer', 'exists:roles,id']];
    }

    public function attributes(): array
    {
        return ['role_id' => 'perfil'];
    }
}
