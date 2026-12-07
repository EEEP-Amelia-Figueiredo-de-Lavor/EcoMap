<?php

namespace App\Http\Requests\Auth;

use App\Http\Requests\ApiRequest;

class UnlockAccountRequest extends ApiRequest
{
    public function rules(): array
    {
        return [
            'identifier' => ['required', 'string', 'max:190'],
            'code' => ['required', 'string', 'regex:/^\d{6}$/'],
        ];
    }

    public function attributes(): array
    {
        return ['identifier' => 'e-mail ou CPF', 'code' => 'código'];
    }

    public function messages(): array
    {
        return ['code.regex' => 'Digite os 6 números do código.'];
    }
}
