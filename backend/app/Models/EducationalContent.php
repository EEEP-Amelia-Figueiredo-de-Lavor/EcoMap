<?php

namespace App\Models;

use App\Enums\ContentStatus;
use App\Models\Concerns\HasUuid;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\SoftDeletes;

class EducationalContent extends Model
{
    use HasFactory, HasUuid, SoftDeletes;

    protected $fillable = [
        'content_category_id', 'title', 'slug', 'summary', 'body',
        'source_reference', 'reading_time_minutes',
    ];

    protected function casts(): array
    {
        return [
            'status' => ContentStatus::class,
            'published_at' => 'datetime',
            'reading_time_minutes' => 'integer',
        ];
    }

    public function category(): BelongsTo
    {
        return $this->belongsTo(ContentCategory::class, 'content_category_id')->withTrashed();
    }

    public function scopePublished(Builder $query): Builder
    {
        return $query->where('educational_contents.status', ContentStatus::Published->value)
            ->whereNotNull('educational_contents.published_at')
            ->where('educational_contents.published_at', '<=', now());
    }
}
