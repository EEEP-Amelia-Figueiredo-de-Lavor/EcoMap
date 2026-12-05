<?php

namespace App\Http\Requests\Auth;

use App\Http\Requests\ApiRequest;

class TwoFactorChallengeRequest extends ApiRequest
{
    public function rules(): array
    {
        return [
            'challenge' => ['required', 'string', 'size:64'],
            'code' => ['required_without:recovery_code', 'nullable', 'string', 'regex:/^\d{6}$/'],
            'recovery_code' => ['required_without:code', 'nullable', 'string', 'max:20'],
        ];
    }

    public function attributes(): array
    {
        return ['code' => 'código', 'recovery_code' => 'código de recuperação'];
    }
}
