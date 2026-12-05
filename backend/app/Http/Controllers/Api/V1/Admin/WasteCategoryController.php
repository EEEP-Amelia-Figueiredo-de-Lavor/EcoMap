<?php

namespace App\Http\Controllers\Api\V1\Admin;

use App\Http\Controllers\Controller;
use App\Http\Requests\Admin\WasteCategoryRequest;
use App\Http\Resources\WasteCategoryResource;
use App\Models\WasteCategory;
use App\Services\WasteCategoryService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

class WasteCategoryController extends Controller
{
    public function __construct(private readonly WasteCategoryService $categories) {}

    public function index(): AnonymousResourceCollection
    {
        return WasteCategoryResource::collection(WasteCategory::query()->withCount('collectionPoints')->ordered()->get());
    }

    public function show(WasteCategory $wasteCategory): WasteCategoryResource
    {
        return new WasteCategoryResource($wasteCategory->loadCount('collectionPoints'));
    }

    public function store(WasteCategoryRequest $request): JsonResponse
    {
        return (new WasteCategoryResource($this->categories->create($request->user(), $request->validated())))
            ->additional(['message' => 'Categoria criada.'])->response()->setStatusCode(201);
    }

    public function update(WasteCategoryRequest $request, WasteCategory $wasteCategory): WasteCategoryResource
    {
        return (new WasteCategoryResource($this->categories->update($request->user(), $wasteCategory, $request->validated())))
            ->additional(['message' => 'Categoria atualizada.']);
    }

    public function destroy(Request $request, WasteCategory $wasteCategory): JsonResponse
    {
        $this->categories->delete($request->user(), $wasteCategory);

        return response()->json(['message' => 'Categoria excluída.']);
    }

    public function reorder(Request $request): JsonResponse
    {
        $data = $request->validate([
            'order' => ['required', 'array', 'min:1'],
            'order.*' => ['uuid', 'distinct', 'exists:waste_categories,uuid'],
        ]);
        $this->categories->reorder($request->user(), $data['order']);

        return response()->json(['message' => 'Ordem atualizada.']);
    }
}
