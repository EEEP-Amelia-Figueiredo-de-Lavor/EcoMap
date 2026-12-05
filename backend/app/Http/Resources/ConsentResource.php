<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class ConsentResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'type' => $this->consent_type->value,
            'label' => $this->consent_type->label(),
            'optional' => $this->consent_type->isOptional(),
            'granted' => $this->revoked_at === null,
            'document_version' => $this->document_version,
            'granted_at' => Dates::iso($this->granted_at),
            'revoked_at' => Dates::iso($this->revoked_at),
        ];
    }
}
