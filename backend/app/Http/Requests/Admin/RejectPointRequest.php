<?php

namespace App\Http\Requests\Admin;

use App\Enums\RejectionReason;
use App\Http\Requests\ApiRequest;
use Illuminate\Validation\Rule;

class RejectPointRequest extends ApiRequest
{
    public function rules(): array
    {
        return [
            'reason_code' => ['required', Rule::enum(RejectionReason::class)],
            'comment' => ['required', 'string', 'min:5', 'max:1000'],
            'duplicate_of' => ['required_if:reason_code,duplicate', 'nullable', 'uuid', 'exists:collection_points,uuid'],
        ];
    }

    public function attributes(): array
    {
        return ['reason_code' => 'motivo', 'comment' => 'explicação para o cidadão', 'duplicate_of' => 'ponto existente'];
    }
}
