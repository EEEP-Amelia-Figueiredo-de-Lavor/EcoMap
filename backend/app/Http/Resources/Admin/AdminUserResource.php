<?php

namespace App\Http\Resources\Admin;

use App\Http\Resources\Dates;
use App\Support\Cpf;
use App\Support\Mask;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** Usuário na área administrativa: e-mail mascarado na lista, completo só no detalhe. CPF sempre mascarado. */
class AdminUserResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $detailed = $this->additional['detailed'] ?? false;

        return [
            'uuid' => $this->uuid,
            'name' => $this->name,
            'email' => $detailed ? $this->email : Mask::email($this->email),
            'email_verified' => $this->hasVerifiedEmail(),
            'cpf_masked' => Cpf::mask($this->cpf_encrypted),
            'phone' => $this->when($detailed, $this->phone),
            'status' => ['value' => $this->status->value, 'label' => $this->status->label()],
            'role' => $this->role ? ['id' => $this->role->id, 'name' => $this->role->name, 'is_system' => $this->role->is_system] : null,
            'two_factor_enabled' => $this->hasTwoFactorEnabled(),
            'last_login_at' => Dates::iso($this->last_login_at),
            'created_at' => Dates::iso($this->created_at),
            'devices_count' => $this->when($detailed, fn () => $this->tokens()->count()),
        ];
    }

    public function detailed(): static
    {
        $this->additional['detailed'] = true;

        return $this;
    }

    public function with(Request $request): array
    {
        return [];
    }
}
