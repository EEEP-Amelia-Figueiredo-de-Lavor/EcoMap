<?php

namespace App\Http\Requests\Admin;

use App\Http\Requests\ApiRequest;

class ReasonRequest extends ApiRequest
{
    public function rules(): array
    {
        return ['reason' => ['required', 'string', 'min:5', 'max:500']];
    }

    public function attributes(): array
    {
        return ['reason' => 'motivo'];
    }
}
