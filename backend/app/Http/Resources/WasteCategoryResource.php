<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class WasteCategoryResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'uuid' => $this->uuid,
            'name' => $this->name,
            'slug' => $this->slug,
            'description' => $this->description,
            'disposal_guidance' => $this->disposal_guidance,
            'health_risk_notes' => $this->health_risk_notes,
            'hazard_level' => $this->hazard_level->value,
            'color_hex' => $this->color_hex,
            'icon_key' => $this->icon_key,
            'sort_order' => $this->sort_order,
            'is_active' => $this->when($request->is('api/v1/admin/*'), $this->is_active),
            'points_count' => $this->when(isset($this->collection_points_count), fn () => (int) $this->collection_points_count),
        ];
    }
}
