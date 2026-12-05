<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;
use Illuminate\Support\Facades\URL;

class EducationalContentResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $detailed = $this->additional['detailed'] ?? false;
        $admin = $request->is('api/v1/admin/*');

        return [
            'uuid' => $this->uuid,
            'title' => $this->title,
            'slug' => $this->slug,
            'summary' => $this->summary,
            'body' => $this->when($detailed || $admin, $this->body),
            'source_reference' => $this->when($detailed || $admin, $this->source_reference),
            'reading_time_minutes' => $this->reading_time_minutes,
            'category' => $this->category ? ['name' => $this->category->name, 'slug' => $this->category->slug] : null,
            'cover_url' => $this->cover_storage_key
                ? URL::temporarySignedRoute('media.cover', now()->addHours(12), ['educationalContent' => $this->uuid])
                : null,
            'published_at' => Dates::iso($this->published_at),
            'status' => $this->when($admin, fn () => ['value' => $this->status->value, 'label' => $this->status->label()]),
            'updated_at' => $this->when($admin, fn () => Dates::iso($this->updated_at)),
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
