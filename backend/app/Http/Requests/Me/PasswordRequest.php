<?php

namespace App\Http\Requests\Me;

use App\Http\Requests\ApiRequest;

/** Senha atual (confirmar senha, excluir conta, desligar 2FA). */
class PasswordRequest extends ApiRequest
{
    public function rules(): array
    {
        return ['password' => ['required', 'string', 'max:255']];
    }

    public function attributes(): array
    {
        return ['password' => 'senha'];
    }
}
