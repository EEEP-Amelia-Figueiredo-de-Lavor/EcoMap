<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Points\SuggestPointRequest;
use App\Http\Resources\SuggestionResource;
use App\Models\CollectionPoint;
use App\Services\CollectionPointService;
use App\Support\Pagination;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

/** "Minhas sugestões": sempre filtradas pelo usuário logado. */
class SuggestionController extends Controller
{
    public function index(Request $request): AnonymousResourceCollection
    {
        return SuggestionResource::collection(
            CollectionPoint::withTrashed()
                ->where('submitted_by_user_id', $request->user()->id)
                ->with(['wasteCategories', 'reviews'])
                ->orderByDesc('created_at')
                ->paginate(Pagination::perPage($request)),
        );
    }

    public function store(SuggestPointRequest $request, CollectionPointService $points): JsonResponse
    {
        $point = $points->suggest($request->user(), $request->validated());

        return (new SuggestionResource($point->load('reviews')))
            ->additional(['message' => 'Sugestão enviada! Nossa equipe vai conferir as informações antes de o ponto aparecer no mapa.'])
            ->response()->setStatusCode(201);
    }

    public function show(Request $request, string $uuid): SuggestionResource
    {
        $point = CollectionPoint::withTrashed()->where('uuid', $uuid)->firstOrFail();
        $this->authorize('viewSuggestion', $point);

        return new SuggestionResource($point->load(['wasteCategories', 'schedules', 'reviews']));
    }
}
