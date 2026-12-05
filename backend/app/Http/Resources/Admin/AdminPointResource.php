<?php

namespace App\Http\Resources\Admin;

use App\Http\Resources\CollectionPointResource;
use App\Http\Resources\Dates;
use App\Http\Resources\PointCategoryResource;
use App\Http\Resources\ScheduleResource;
use App\Support\Mask;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** Ponto na área administrativa, com situação, autoria e histórico. Sem CPF. */
class AdminPointResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $submitter = $this->relationLoaded('submittedBy') ? $this->submittedBy : null;

        return [
            'uuid' => $this->uuid,
            'name' => $this->name,
            'description' => $this->description,
            'point_type' => ['value' => $this->point_type->value, 'label' => $this->point_type->label()],
            'status' => ['value' => $this->status->value, 'label' => $this->status->label()],
            'address' => CollectionPointResource::address($this->resource),
            'latitude' => (float) $this->latitude,
            'longitude' => (float) $this->longitude,
            'phone' => $this->phone,
            'email' => $this->email,
            'website' => $this->website,
            'google_place_id' => $this->google_place_id,
            'is_suggestion' => $this->created_by_user_id === null,
            'possible_duplicate' => $this->when(isset($this->possible_duplicate), fn () => (bool) $this->possible_duplicate),
            'distance_m' => $this->when(isset($this->distance_m), fn () => (int) round($this->distance_m)),
            'categories' => PointCategoryResource::collection($this->whenLoaded('wasteCategories')),
            'schedules' => ScheduleResource::collection($this->whenLoaded('schedules')),
            'submitted_by' => $this->when($this->relationLoaded('submittedBy'), fn () => $submitter ? [
                'name' => $submitter->name,
                'email_masked' => Mask::email($submitter->email),
                'member_since' => Dates::iso($submitter->created_at),
                'suggestions' => $this->additional['submitter_stats'] ?? null,
            ] : null),
            'reviews' => $this->when($this->relationLoaded('reviews'), fn () => $this->reviews->map(fn ($r) => [
                'previous_status' => $r->previous_status?->value,
                'new_status' => $r->new_status->value,
                'reason_code' => $r->reason_code?->value,
                'reason' => $r->reason_code?->label(),
                'comment' => $r->comment,
                'duplicate_of' => $r->duplicateOf ? ['uuid' => $r->duplicateOf->uuid, 'name' => $r->duplicateOf->name] : null,
                'reviewer' => $r->reviewer?->name,
                'created_at' => Dates::iso($r->created_at),
            ])->values()),
            'reviewed_at' => Dates::iso($this->reviewed_at),
            'created_at' => Dates::iso($this->created_at),
            'updated_at' => Dates::iso($this->updated_at),
        ];
    }
}
