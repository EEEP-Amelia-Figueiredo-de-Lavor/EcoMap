<?php

namespace App\Models;

use App\Enums\CollectionPointStatus;
use App\Enums\PointType;
use App\Models\Concerns\HasUuid;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\SoftDeletes;

class CollectionPoint extends Model
{
    use HasFactory, HasUuid, SoftDeletes;

    /**
     * Dados editáveis do ponto. status e os campos *_by_user_id / reviewed_at
     * são definidos apenas pelo CollectionPointService.
     */
    protected $fillable = [
        'name', 'description', 'point_type', 'phone', 'email', 'website',
        'street', 'number', 'complement', 'neighborhood', 'city', 'state', 'postal_code',
        'latitude', 'longitude', 'google_place_id',
    ];

    /** A coluna espacial é gerada pelo banco e nunca é lida diretamente. */
    protected $hidden = ['location'];

    protected function casts(): array
    {
        return [
            'point_type' => PointType::class,
            'status' => CollectionPointStatus::class,
            'latitude' => 'float',
            'longitude' => 'float',
            'reviewed_at' => 'datetime',
        ];
    }

    public function wasteCategories(): BelongsToMany
    {
        return $this->belongsToMany(WasteCategory::class, 'collection_point_waste_categories')
            ->withPivot('conditions', 'created_at');
    }

    public function schedules(): HasMany
    {
        return $this->hasMany(CollectionPointSchedule::class)->orderBy('weekday')->orderBy('opens_at');
    }

    public function reviews(): HasMany
    {
        return $this->hasMany(CollectionPointReview::class)->orderBy('created_at')->orderBy('id');
    }

    public function submittedBy(): BelongsTo
    {
        return $this->belongsTo(User::class, 'submitted_by_user_id')->withTrashed();
    }

    public function reviewedBy(): BelongsTo
    {
        return $this->belongsTo(User::class, 'reviewed_by_user_id')->withTrashed();
    }

    public function scopeActive(Builder $query): Builder
    {
        return $query->where('collection_points.status', CollectionPointStatus::Active->value);
    }

    public function latestRejection(): ?CollectionPointReview
    {
        return $this->reviews->where('new_status', CollectionPointStatus::Rejected)->last();
    }
}
