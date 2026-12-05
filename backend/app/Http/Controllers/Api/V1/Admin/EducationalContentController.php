<?php

namespace App\Http\Controllers\Api\V1\Admin;

use App\Enums\ContentStatus;
use App\Http\Controllers\Controller;
use App\Http\Requests\Admin\CoverRequest;
use App\Http\Requests\Admin\EducationalContentRequest;
use App\Http\Resources\EducationalContentResource;
use App\Models\EducationalContent;
use App\Services\EducationalContentService;
use App\Support\Pagination;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Validation\Rule;

class EducationalContentController extends Controller
{
    public function __construct(private readonly EducationalContentService $contents) {}

    public function index(Request $request): AnonymousResourceCollection
    {
        $request->validate([
            'status' => ['sometimes', 'nullable', Rule::enum(ContentStatus::class)],
            'category' => ['sometimes', 'nullable', 'string', 'max:140'],
            'search' => ['sometimes', 'nullable', 'string', 'max:100'],
        ]);

        $query = EducationalContent::query()->with('category')
            ->when($request->filled('status'), fn ($q) => $q->where('status', $request->input('status')))
            ->when($request->filled('category'), fn ($q) => $q->whereHas('category', fn ($c) => $c->where('slug', $request->input('category'))))
            ->when($request->filled('search'), fn ($q) => $q->where('title', 'like', '%'.addcslashes((string) $request->input('search'), '%_\\').'%'))
            ->orderByDesc('updated_at');

        return EducationalContentResource::collection($query->paginate(Pagination::perPage($request))->withQueryString());
    }

    public function show(EducationalContent $educationalContent): EducationalContentResource
    {
        return (new EducationalContentResource($educationalContent->load('category')))->detailed();
    }

    public function store(EducationalContentRequest $request): JsonResponse
    {
        $content = $this->contents->create($request->user(), $request->contentData());

        return (new EducationalContentResource($content->load('category')))->detailed()
            ->additional(['message' => 'Rascunho salvo.'])->response()->setStatusCode(201);
    }

    public function update(EducationalContentRequest $request, EducationalContent $educationalContent): EducationalContentResource
    {
        $content = $this->contents->update($request->user(), $educationalContent->load('category'), $request->contentData());

        return (new EducationalContentResource($content->load('category')))->detailed()->additional(['message' => 'Conteúdo salvo.']);
    }

    public function status(Request $request, EducationalContent $educationalContent): EducationalContentResource
    {
        $data = $request->validate(['status' => ['required', Rule::enum(ContentStatus::class)]]);
        $status = ContentStatus::from($data['status']);
        $content = $this->contents->changeStatus($request->user(), $educationalContent->load('category'), $status);

        $message = match ($status) {
            ContentStatus::Published => 'Conteúdo publicado.',
            ContentStatus::Archived => 'Conteúdo arquivado.',
            ContentStatus::Draft => 'Conteúdo voltou para rascunho.',
        };

        return (new EducationalContentResource($content))->detailed()->additional(['message' => $message]);
    }

    public function cover(CoverRequest $request, EducationalContent $educationalContent): EducationalContentResource
    {
        $content = $this->contents->setCover($request->user(), $educationalContent, $request->file('cover'));

        return (new EducationalContentResource($content->load('category')))->detailed()->additional(['message' => 'Capa atualizada.']);
    }

    public function removeCover(Request $request, EducationalContent $educationalContent): EducationalContentResource
    {
        $content = $this->contents->removeCover($request->user(), $educationalContent);

        return (new EducationalContentResource($content->load('category')))->detailed()->additional(['message' => 'Capa removida.']);
    }

    public function destroy(Request $request, EducationalContent $educationalContent): JsonResponse
    {
        $this->contents->delete($request->user(), $educationalContent);

        return response()->json(['message' => 'Conteúdo excluído.']);
    }
}
