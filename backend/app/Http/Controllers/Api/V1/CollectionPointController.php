<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Points\SearchPointsRequest;
use App\Http\Resources\CollectionPointResource;
use App\Models\CollectionPoint;
use App\Services\CollectionPointService;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

/** Pontos ativos (consulta pública do mapa). */
class CollectionPointController extends Controller
{
    public function index(SearchPointsRequest $request, CollectionPointService $points): AnonymousResourceCollection
    {
        return CollectionPointResource::collection($points->searchActive($request->filters()));
    }

    public function show(string $uuid): CollectionPointResource
    {
        $point = CollectionPoint::query()->active()->where('uuid', $uuid)
            ->with(['wasteCategories' => fn ($q) => $q->active()->ordered(), 'schedules'])
            ->firstOrFail();

        return new CollectionPointResource($point);
    }
}
