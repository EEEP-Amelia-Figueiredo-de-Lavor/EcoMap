<?php

namespace App\Http\Requests\Points;

use App\Http\Requests\ApiRequest;

class SuggestPointRequest extends ApiRequest
{
    public function rules(): array
    {
        return PointRules::rules();
    }

    public function attributes(): array
    {
        return PointRules::attributes();
    }
}
