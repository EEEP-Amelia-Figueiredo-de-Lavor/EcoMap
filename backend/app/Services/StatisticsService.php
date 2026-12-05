<?php

namespace App\Services;

use App\Enums\CollectionPointStatus;
use App\Enums\ContentStatus;
use App\Enums\RejectionReason;
use App\Models\CollectionPoint;
use App\Models\CollectionPointReview;
use App\Models\EducationalContent;
use App\Models\User;
use App\Models\WasteCategory;
use Illuminate\Support\Facades\DB;

class StatisticsService
{
    /** Indicadores do início da área administrativa. */
    public function dashboard(): array
    {
        return [
            'pending_suggestions' => CollectionPoint::query()->where('status', CollectionPointStatus::Pending)->count(),
            'users' => User::query()->count(),
            'active_points' => CollectionPoint::query()->active()->count(),
            'published_contents' => EducationalContent::query()->published()->count(),
        ];
    }

    public function statistics(): array
    {
        $since = now()->subDays(30);

        $byCategory = WasteCategory::query()
            ->ordered()
            ->get()
            ->map(fn (WasteCategory $c) => [
                'uuid' => $c->uuid,
                'name' => $c->name,
                'color_hex' => $c->color_hex,
                'icon_key' => $c->icon_key,
                'active_points' => $c->collectionPoints()->active()->count(),
            ])->values();

        $byCity = CollectionPoint::query()->active()
            ->select('city', 'state', DB::raw('COUNT(*) AS total'))
            ->groupBy('city', 'state')
            ->orderByDesc('total')
            ->limit(20)
            ->get()
            ->map(fn ($row) => ['city' => $row->city, 'state' => $row->state, 'active_points' => (int) $row->total]);

        // Sugestões recebidas = pontos que passaram pela fila de aprovação
        // (ainda pendentes ou com avaliação a partir de "pending").
        $received = CollectionPoint::withTrashed()
            ->where('created_at', '>=', $since)
            ->where(fn ($q) => $q->where('status', CollectionPointStatus::Pending)
                ->orWhereHas('reviews', fn ($r) => $r->where('previous_status', CollectionPointStatus::Pending)))
            ->count();

        $reviews = CollectionPointReview::query()
            ->where('created_at', '>=', $since)
            ->where('previous_status', CollectionPointStatus::Pending);

        $reasons = (clone $reviews)
            ->where('new_status', CollectionPointStatus::Rejected)
            ->whereNotNull('reason_code')
            ->select('reason_code', DB::raw('COUNT(*) AS total'))
            ->groupBy('reason_code')
            ->orderByDesc('total')
            ->get()
            ->map(fn ($row) => [
                'reason_code' => $row->reason_code->value,
                'label' => $row->reason_code->label(),
                'total' => (int) $row->total,
            ]);

        return [
            'points_by_category' => $byCategory,
            'points_by_city' => $byCity,
            'suggestions_last_30_days' => [
                'received' => $received,
                'approved' => (clone $reviews)->where('new_status', CollectionPointStatus::Active)->count(),
                'rejected' => (clone $reviews)->where('new_status', CollectionPointStatus::Rejected)->count(),
            ],
            'rejection_reasons' => $reasons,
            'rejection_reason_labels' => collect(RejectionReason::cases())->mapWithKeys(fn ($r) => [$r->value => $r->label()]),
            'contents' => [
                'published' => EducationalContent::query()->where('status', ContentStatus::Published)->count(),
                'draft' => EducationalContent::query()->where('status', ContentStatus::Draft)->count(),
            ],
        ];
    }
}
