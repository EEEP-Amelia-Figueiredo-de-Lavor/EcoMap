<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class DeviceResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $current = $request->user()?->currentAccessToken();

        return [
            'uuid' => $this->uuid,
            'name' => $this->name,
            'last_used_at' => Dates::iso($this->last_used_at),
            'created_at' => Dates::iso($this->created_at),
            'expires_at' => Dates::iso($this->expires_at),
            'is_current' => $current && $current->id === $this->id,
        ];
    }
}
