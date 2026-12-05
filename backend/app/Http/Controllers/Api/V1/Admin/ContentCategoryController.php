<?php

namespace App\Http\Controllers\Api\V1\Admin;

use App\Http\Controllers\Controller;
use App\Http\Requests\Admin\ContentCategoryRequest;
use App\Http\Resources\ContentCategoryResource;
use App\Models\ContentCategory;
use App\Services\ContentCategoryService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

class ContentCategoryController extends Controller
{
    public function __construct(private readonly ContentCategoryService $categories) {}

    public function index(): AnonymousResourceCollection
    {
        return ContentCategoryResource::collection(ContentCategory::query()->withCount('contents')->ordered()->get());
    }

    public function store(ContentCategoryRequest $request): JsonResponse
    {
        return (new ContentCategoryResource($this->categories->create($request->user(), $request->validated())))
            ->additional(['message' => 'Categoria criada.'])->response()->setStatusCode(201);
    }

    public function update(ContentCategoryRequest $request, ContentCategory $contentCategory): ContentCategoryResource
    {
        return (new ContentCategoryResource($this->categories->update($request->user(), $contentCategory, $request->validated())))
            ->additional(['message' => 'Categoria atualizada.']);
    }

    public function destroy(Request $request, ContentCategory $contentCategory): JsonResponse
    {
        $this->categories->delete($request->user(), $contentCategory);

        return response()->json(['message' => 'Categoria excluída.']);
    }
}
