<?php

namespace App\Http\Resources;

use App\Services\ScheduleService;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** Ponto de coleta público (mapa, detalhes e tipos aceitos). */
class CollectionPointResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $detailed = $this->relationLoaded('schedules');

        return [
            'uuid' => $this->uuid,
            'name' => $this->name,
            'description' => $this->when($detailed, $this->description),
            'point_type' => ['value' => $this->point_type->value, 'label' => $this->point_type->label()],
            'address' => self::address($this->resource),
            'latitude' => (float) $this->latitude,
            'longitude' => (float) $this->longitude,
            'phone' => $this->phone,
            'email' => $this->when($detailed, $this->email),
            'website' => $this->website,
            'distance_m' => $this->when(isset($this->distance_m), fn () => (int) round($this->distance_m)),
            'categories' => PointCategoryResource::collection($this->whenLoaded('wasteCategories')),
            'schedules' => $this->when($detailed, fn () => ScheduleResource::collection($this->schedules)),
            'opening_status' => $this->when($detailed, fn () => app(ScheduleService::class)->openingStatus($this->schedules)),
        ];
    }

    /** @return array<string, ?string> */
    public static function address($point): array
    {
        $line1 = trim($point->street.($point->number ? ', '.$point->number : ''));
        $parts = array_filter([$line1, $point->complement, $point->neighborhood, $point->city.' - '.$point->state]);

        return [
            'street' => $point->street,
            'number' => $point->number,
            'complement' => $point->complement,
            'neighborhood' => $point->neighborhood,
            'city' => $point->city,
            'state' => $point->state,
            'postal_code' => $point->postal_code,
            'formatted' => implode(', ', $parts),
        ];
    }
}
