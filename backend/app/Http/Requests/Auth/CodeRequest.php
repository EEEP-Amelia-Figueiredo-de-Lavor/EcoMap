<?php

namespace App\Http\Requests\Auth;

use App\Http\Requests\ApiRequest;

class CodeRequest extends ApiRequest
{
    public function rules(): array
    {
        return ['code' => ['required', 'string', 'regex:/^\d{6}$/']];
    }

    public function messages(): array
    {
        return ['code.regex' => 'Digite os 6 números do código.'];
    }
}
