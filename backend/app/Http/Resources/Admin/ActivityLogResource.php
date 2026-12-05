<?php

namespace App\Http\Resources\Admin;

use App\Http\Resources\Dates;
use App\Support\Mask;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class ActivityLogResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'actor' => $this->user_email_snapshot ? [
                'name' => $this->actor_name,
                'email_masked' => Mask::email($this->user_email_snapshot),
            ] : null,
            'action' => $this->action,
            'entity_type' => $this->entity_type,
            'changes' => $this->changes,
            'ip_address' => $this->ip_address,
            'user_agent' => $this->user_agent,
            'created_at' => Dates::iso($this->created_at),
        ];
    }
}
