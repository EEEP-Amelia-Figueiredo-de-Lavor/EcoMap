<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class ContentCategoryResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'name' => $this->name,
            'slug' => $this->slug,
            'description' => $this->description,
            'sort_order' => $this->sort_order,
            'is_active' => $this->when($request->is('api/v1/admin/*'), $this->is_active),
            'contents_count' => $this->when(isset($this->contents_count), fn () => (int) $this->contents_count),
        ];
    }
}
