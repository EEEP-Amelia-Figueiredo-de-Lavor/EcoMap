<?php

namespace App\Http\Requests\Admin;

use App\Http\Requests\ApiRequest;
use App\Support\PermissionCatalog;
use Illuminate\Validation\Rule;

class RoleRequest extends ApiRequest
{
    public function rules(): array
    {
        $role = $this->route('role');
        $req = $role ? 'sometimes' : 'required';

        return [
            'name' => [$req, 'string', 'min:3', 'max:80', Rule::unique('roles', 'name')->ignore($role?->id)],
            'description' => ['sometimes', 'nullable', 'string', 'max:255'],
            'permissions' => [$req, 'array'],
            'permissions.*' => ['string', Rule::in(PermissionCatalog::slugs())],
        ];
    }

    public function attributes(): array
    {
        return ['name' => 'nome', 'description' => 'descrição', 'permissions' => 'permissões'];
    }
}
