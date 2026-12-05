<?php

namespace App\Models;

use App\Enums\CollectionPointStatus;
use App\Enums\RejectionReason;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/** Histórico append-only: a aplicação não altera nem apaga registros. */
class CollectionPointReview extends Model
{
    public const UPDATED_AT = null;

    protected $fillable = [
        'reviewer_user_id', 'previous_status', 'new_status', 'reason_code',
        'duplicate_of_collection_point_id', 'comment',
    ];

    protected function casts(): array
    {
        return [
            'previous_status' => CollectionPointStatus::class,
            'new_status' => CollectionPointStatus::class,
            'reason_code' => RejectionReason::class,
        ];
    }

    protected static function booted(): void
    {
        static::updating(fn () => false);
        static::deleting(fn () => false);
    }

    public function collectionPoint(): BelongsTo
    {
        return $this->belongsTo(CollectionPoint::class)->withTrashed();
    }

    public function reviewer(): BelongsTo
    {
        return $this->belongsTo(User::class, 'reviewer_user_id')->withTrashed();
    }

    public function duplicateOf(): BelongsTo
    {
        return $this->belongsTo(CollectionPoint::class, 'duplicate_of_collection_point_id')->withTrashed();
    }
}
