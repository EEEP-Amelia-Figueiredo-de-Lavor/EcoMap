<?php

namespace App\Http\Requests\Admin;

use App\Http\Requests\ApiRequest;
use App\Http\Requests\Points\PointRules;
use Illuminate\Validation\Rule;

class SavePointRequest extends ApiRequest
{
    public function rules(): array
    {
        $point = $this->route('collectionPoint');
        $rules = PointRules::rules(partial: $this->isMethod('patch') || $this->isMethod('put'));
        $rules['google_place_id'] = ['sometimes', 'nullable', 'string', 'max:255',
            Rule::unique('collection_points', 'google_place_id')->ignore($point?->id)];

        return $rules;
    }

    public function attributes(): array
    {
        return PointRules::attributes();
    }
}
