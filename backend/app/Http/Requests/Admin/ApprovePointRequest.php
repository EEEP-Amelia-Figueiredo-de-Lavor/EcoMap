<?php

namespace App\Http\Requests\Admin;

use App\Http\Requests\ApiRequest;
use App\Http\Requests\Points\PointRules;

/** Aprovação com correções opcionais (mesmos campos da sugestão, todos opcionais). */
class ApprovePointRequest extends ApiRequest
{
    public function rules(): array
    {
        return PointRules::rules(partial: true);
    }

    public function attributes(): array
    {
        return PointRules::attributes();
    }
}
