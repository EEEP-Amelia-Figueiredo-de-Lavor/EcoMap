<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** Dados do próprio usuário. */
class MeResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'uuid' => $this->uuid,
            'name' => $this->name,
            'email' => $this->email,
            'email_verified' => $this->hasVerifiedEmail(),
            'phone' => $this->phone,
            'is_admin' => $this->isAdmin(),
            'role' => $this->isAdmin() ? [
                'name' => $this->role?->name,
                'is_system' => (bool) $this->role?->is_system,
                'permissions' => array_keys($this->permissionSlugs()),
            ] : null,
            'two_factor_enabled' => $this->hasTwoFactorEnabled(),
            'must_change_password' => $this->must_change_password,
            'status' => $this->status->value,
            'created_at' => Dates::iso($this->created_at),
            'suggestions_count' => $this->suggestedPoints()->withTrashed()->count(),
        ];
    }
}
