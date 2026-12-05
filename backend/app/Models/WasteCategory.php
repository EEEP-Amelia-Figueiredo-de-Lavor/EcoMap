<?php

namespace App\Models;

use App\Enums\HazardLevel;
use App\Models\Concerns\HasUuid;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\SoftDeletes;

class WasteCategory extends Model
{
    use HasFactory, HasUuid, SoftDeletes;

    /** Ícones disponíveis no app (Phosphor), mapeados por icon_key. */
    public const ICON_KEYS = ['paper', 'metal', 'glass', 'plastic', 'electronics', 'organic', 'wood', 'battery', 'oil', 'medicine', 'textile', 'other'];

    protected $fillable = [
        'name', 'slug', 'description', 'disposal_guidance', 'health_risk_notes',
        'hazard_level', 'color_hex', 'icon_key', 'is_active', 'sort_order',
    ];

    protected function casts(): array
    {
        return [
            'hazard_level' => HazardLevel::class,
            'is_active' => 'boolean',
            'sort_order' => 'integer',
        ];
    }

    public function collectionPoints(): BelongsToMany
    {
        return $this->belongsToMany(CollectionPoint::class, 'collection_point_waste_categories')
            ->withPivot('conditions');
    }

    public function scopeActive(Builder $query): Builder
    {
        return $query->where('is_active', true);
    }

    public function scopeOrdered(Builder $query): Builder
    {
        return $query->orderBy('sort_order')->orderBy('name');
    }
}
