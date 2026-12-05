<?php

namespace App\Http\Requests\Me;

use App\Http\Requests\ApiRequest;
use App\Support\PasswordRules;

class ChangePasswordRequest extends ApiRequest
{
    public function rules(): array
    {
        return [
            'current_password' => ['required', 'string', 'max:255'],
            'password' => ['required', 'string', 'max:255', 'confirmed', PasswordRules::for($this->user()->isAdmin())],
        ];
    }

    public function attributes(): array
    {
        return ['current_password' => 'senha atual', 'password' => 'nova senha'];
    }
}
