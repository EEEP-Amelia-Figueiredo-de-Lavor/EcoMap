<?php

namespace App\Http\Requests\Me;

use App\Http\Requests\ApiRequest;

class UpdateConsentRequest extends ApiRequest
{
    public function rules(): array
    {
        return ['granted' => ['required', 'boolean']];
    }
}
