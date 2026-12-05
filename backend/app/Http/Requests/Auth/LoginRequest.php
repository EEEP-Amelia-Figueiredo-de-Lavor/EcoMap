<?php

namespace App\Http\Requests\Auth;

use App\Http\Requests\ApiRequest;

class LoginRequest extends ApiRequest
{
    public function rules(): array
    {
        return [
            'identifier' => ['required', 'string', 'max:190'],
            'password' => ['required', 'string', 'max:255'],
            'device_name' => ['required', 'string', 'max:120'],
        ];
    }

    public function attributes(): array
    {
        return ['identifier' => 'e-mail ou CPF', 'password' => 'senha', 'device_name' => 'nome do aparelho'];
    }
}
