<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** Categoria aceita por um ponto, com a condição do ponto. */
class PointCategoryResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'uuid' => $this->uuid,
            'name' => $this->name,
            'slug' => $this->slug,
            'color_hex' => $this->color_hex,
            'icon_key' => $this->icon_key,
            'conditions' => $this->pivot?->conditions,
        ];
    }
}
