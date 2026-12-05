<?php

namespace App\Http\Controllers\Api\V1\Admin;

use App\Enums\CollectionPointStatus;
use App\Enums\RejectionReason;
use App\Http\Controllers\Controller;
use App\Http\Requests\Admin\ApprovePointRequest;
use App\Http\Requests\Admin\RejectPointRequest;
use App\Http\Requests\Admin\SavePointRequest;
use App\Http\Resources\Admin\AdminPointResource;
use App\Models\CollectionPoint;
use App\Services\CollectionPointService;
use App\Support\Pagination;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Validation\Rule;

class CollectionPointController extends Controller
{
    public function __construct(private readonly CollectionPointService $points) {}

    /**
     * Lista com filtros. Pendentes em ordem de chegada (mais antigas no topo).
     */
    public function index(Request $request): AnonymousResourceCollection
    {
        $request->validate([
            'status' => ['sometimes', 'nullable', Rule::enum(CollectionPointStatus::class)],
            'suggestions_only' => ['sometimes', 'boolean'],
            'category' => ['sometimes', 'nullable', 'uuid'],
            'city' => ['sometimes', 'nullable', 'string', 'max:120'],
            'point_type' => ['sometimes', 'nullable', 'string', 'max:30'],
            'search' => ['sometimes', 'nullable', 'string', 'max:100'],
            'from' => ['sometimes', 'nullable', 'date'],
            'to' => ['sometimes', 'nullable', 'date'],
            'possible_duplicate' => ['sometimes', 'boolean'],
        ]);

        $query = CollectionPoint::query()->select('collection_points.*')->with('wasteCategories');
        CollectionPointService::withPossibleDuplicate($query);

        $status = $request->input('status');
        if ($status) {
            $query->where('collection_points.status', $status);
        }
        if ($request->boolean('suggestions_only')) {
            $query->whereNull('collection_points.created_by_user_id');
        }
        if ($request->filled('category')) {
            $query->whereHas('wasteCategories', fn ($q) => $q->where('waste_categories.uuid', $request->input('category')));
        }
        if ($request->filled('city')) {
            $query->where('collection_points.city', 'like', addcslashes((string) $request->input('city'), '%_\\').'%');
        }
        if ($request->filled('point_type')) {
            $query->where('collection_points.point_type', $request->input('point_type'));
        }
        if ($request->filled('search')) {
            $query->where('collection_points.name', 'like', '%'.addcslashes((string) $request->input('search'), '%_\\').'%');
        }
        if ($request->filled('from')) {
            $query->where('collection_points.created_at', '>=', $request->date('from')->startOfDay());
        }
        if ($request->filled('to')) {
            $query->where('collection_points.created_at', '<=', $request->date('to')->endOfDay());
        }
        if ($request->boolean('possible_duplicate')) {
            $query->having('possible_duplicate', 1);
        }

        if ($status === CollectionPointStatus::Pending->value) {
            $query->orderBy('collection_points.created_at')->orderBy('collection_points.id');
        } elseif (in_array($status, ['rejected'], true) || $request->boolean('suggestions_only')) {
            $query->orderByDesc('collection_points.reviewed_at')->orderByDesc('collection_points.id');
        } else {
            $query->orderBy('collection_points.name');
        }

        return AdminPointResource::collection($query->paginate(Pagination::perPage($request))->withQueryString());
    }

    public function show(CollectionPoint $collectionPoint): AdminPointResource
    {
        $collectionPoint->load(['wasteCategories', 'schedules', 'submittedBy', 'reviews.reviewer', 'reviews.duplicateOf']);

        $stats = null;
        if ($collectionPoint->submitted_by_user_id) {
            $counts = CollectionPoint::withTrashed()->where('submitted_by_user_id', $collectionPoint->submitted_by_user_id)
                ->selectRaw('COUNT(*) AS total')
                ->selectRaw("SUM(CASE WHEN status IN ('active', 'inactive') THEN 1 ELSE 0 END) AS approved")
                ->selectRaw("SUM(CASE WHEN status = 'rejected' THEN 1 ELSE 0 END) AS rejected")
                ->toBase()
                ->first();
            $stats = ['total' => (int) $counts->total, 'approved' => (int) $counts->approved, 'rejected' => (int) $counts->rejected];
        }

        return (new AdminPointResource($collectionPoint))->additional(['submitter_stats' => $stats]);
    }

    public function nearby(CollectionPoint $collectionPoint): AnonymousResourceCollection
    {
        return AdminPointResource::collection($this->points->nearby($collectionPoint));
    }

    public function store(SavePointRequest $request): JsonResponse
    {
        $point = $this->points->create($request->user(), $request->validated());

        return (new AdminPointResource($point))->additional(['message' => 'Ponto cadastrado e publicado no mapa.'])
            ->response()->setStatusCode(201);
    }

    public function update(SavePointRequest $request, CollectionPoint $collectionPoint): AdminPointResource
    {
        $point = $this->points->update($request->user(), $collectionPoint, $request->validated());

        return (new AdminPointResource($point))->additional(['message' => 'Ponto atualizado.']);
    }

    public function destroy(Request $request, CollectionPoint $collectionPoint): JsonResponse
    {
        $this->points->delete($request->user(), $collectionPoint);

        return response()->json(['message' => 'Ponto excluído.']);
    }

    public function approve(ApprovePointRequest $request, CollectionPoint $collectionPoint): JsonResponse
    {
        $point = $this->points->approve($request->user(), $collectionPoint, $request->validated());

        return $this->withNext($point, 'Ponto aprovado e publicado no mapa.');
    }

    public function reject(RejectPointRequest $request, CollectionPoint $collectionPoint): JsonResponse
    {
        $duplicateOf = $request->filled('duplicate_of')
            ? CollectionPoint::query()->where('uuid', $request->input('duplicate_of'))->firstOrFail()
            : null;

        $point = $this->points->reject(
            $request->user(), $collectionPoint,
            RejectionReason::from($request->input('reason_code')),
            (string) $request->input('comment'),
            $duplicateOf,
        );

        return $this->withNext($point, 'Sugestão recusada. O cidadão verá a explicação em Minhas sugestões.');
    }

    public function activate(Request $request, CollectionPoint $collectionPoint): AdminPointResource
    {
        return (new AdminPointResource($this->points->activate($request->user(), $collectionPoint)->load('wasteCategories')))
            ->additional(['message' => 'Ponto ativado.']);
    }

    public function deactivate(Request $request, CollectionPoint $collectionPoint): AdminPointResource
    {
        return (new AdminPointResource($this->points->deactivate($request->user(), $collectionPoint)->load('wasteCategories')))
            ->additional(['message' => 'Ponto desativado. Ele não aparece mais no mapa.']);
    }

    /** Depois de avaliar, devolve a próxima pendente (a mais antiga). */
    private function withNext(CollectionPoint $point, string $message): JsonResponse
    {
        $next = CollectionPoint::query()->where('status', CollectionPointStatus::Pending)
            ->orderBy('created_at')->orderBy('id')->first();

        return response()->json([
            'message' => $message,
            'data' => new AdminPointResource($point->load('wasteCategories')),
            'next' => $next ? [
                'uuid' => $next->uuid,
                'name' => $next->name,
                'created_at' => $next->created_at?->format('Y-m-d\TH:i:s\Z'),
            ] : null,
        ]);
    }
}
