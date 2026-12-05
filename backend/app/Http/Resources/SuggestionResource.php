<?php

namespace App\Http\Resources;

use App\Enums\CollectionPointStatus;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** "Minhas sugestões": situação e, se recusada, o motivo exibido ao cidadão. */
class SuggestionResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $rejection = $this->status === CollectionPointStatus::Rejected ? $this->latestRejection() : null;

        return [
            'uuid' => $this->uuid,
            'name' => $this->name,
            'description' => $this->description,
            'point_type' => ['value' => $this->point_type->value, 'label' => $this->point_type->label()],
            'address' => CollectionPointResource::address($this->resource),
            'latitude' => (float) $this->latitude,
            'longitude' => (float) $this->longitude,
            'phone' => $this->phone,
            'website' => $this->website,
            'status' => ['value' => $this->status->value, 'label' => $this->status->label()],
            'is_on_map' => $this->status === CollectionPointStatus::Active && ! $this->trashed(),
            'categories' => PointCategoryResource::collection($this->whenLoaded('wasteCategories')),
            'schedules' => ScheduleResource::collection($this->whenLoaded('schedules')),
            'rejection' => $rejection ? [
                'reason_code' => $rejection->reason_code?->value,
                'reason' => $rejection->reason_code?->label(),
                'comment' => $rejection->comment,
            ] : null,
            'created_at' => Dates::iso($this->created_at),
            'reviewed_at' => Dates::iso($this->reviewed_at),
        ];
    }
}
