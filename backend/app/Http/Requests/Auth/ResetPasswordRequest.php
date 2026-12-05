<?php

namespace App\Http\Requests\Auth;

use App\Http\Requests\ApiRequest;
use App\Services\Auth\AuthService;
use App\Support\PasswordRules;

class ResetPasswordRequest extends ApiRequest
{
    public function rules(): array
    {
        $user = app(AuthService::class)->findByIdentifier((string) $this->input('identifier'));

        return [
            'identifier' => ['required', 'string', 'max:190'],
            'code' => ['required', 'string', 'regex:/^\d{6}$/'],
            'password' => ['required', 'string', 'max:255', 'confirmed', PasswordRules::for((bool) $user?->isAdmin())],
        ];
    }

    public function attributes(): array
    {
        return ['identifier' => 'e-mail ou CPF', 'code' => 'código', 'password' => 'nova senha'];
    }

    public function messages(): array
    {
        return ['code.regex' => 'Digite os 6 números do código.'];
    }
}
