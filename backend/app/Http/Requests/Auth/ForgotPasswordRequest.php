<?php

namespace App\Http\Requests\Auth;

use App\Http\Requests\ApiRequest;

class ForgotPasswordRequest extends ApiRequest
{
    public function rules(): array
    {
        return ['identifier' => ['required', 'string', 'max:190']];
    }

    public function attributes(): array
    {
        return ['identifier' => 'e-mail ou CPF'];
    }
}
