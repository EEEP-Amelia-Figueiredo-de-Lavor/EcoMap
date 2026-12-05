<?php

namespace App\Http\Controllers\Api\V1;

use App\Enums\LegalDocument;
use App\Http\Controllers\Controller;
use App\Http\Resources\ContentCategoryResource;
use App\Http\Resources\EducationalContentResource;
use App\Http\Resources\WasteCategoryResource;
use App\Models\ContentCategory;
use App\Models\EducationalContent;
use App\Models\WasteCategory;
use App\Services\SettingsService;
use App\Support\Pagination;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

/** Rotas públicas: categorias, conteúdos publicados e textos legais. */
class CatalogController extends Controller
{
    public function wasteCategories(): AnonymousResourceCollection
    {
        return WasteCategoryResource::collection(WasteCategory::query()->active()->ordered()->get());
    }

    public function wasteCategory(string $uuid): WasteCategoryResource
    {
        return new WasteCategoryResource(WasteCategory::query()->active()->where('uuid', $uuid)->firstOrFail());
    }

    public function contentCategories(): AnonymousResourceCollection
    {
        return ContentCategoryResource::collection(ContentCategory::query()->active()->ordered()->get());
    }

    public function contents(Request $request): AnonymousResourceCollection
    {
        $request->validate([
            'category' => ['sometimes', 'nullable', 'string', 'max:140'],
            'search' => ['sometimes', 'nullable', 'string', 'max:100'],
        ]);

        $query = EducationalContent::query()
            ->published()
            ->with('category')
            ->whereHas('category', fn ($q) => $q->active());

        if ($request->filled('category')) {
            $query->whereHas('category', fn ($q) => $q->where('slug', $request->input('category')));
        }

        if ($request->filled('search')) {
            $term = trim((string) $request->input('search'));
            // Busca textual pelo índice FULLTEXT, sempre com status = published.
            $query->where(function ($q) use ($term) {
                $q->whereFullText(['title', 'summary', 'body'], $term)
                    ->orWhere('title', 'like', '%'.addcslashes($term, '%_\\').'%');
            });
        }

        return EducationalContentResource::collection(
            $query->orderByDesc('published_at')->paginate(Pagination::perPage($request))->withQueryString(),
        );
    }

    public function content(string $slug): EducationalContentResource
    {
        $content = EducationalContent::query()->published()->with('category')
            ->whereHas('category', fn ($q) => $q->active())
            ->where('slug', $slug)->firstOrFail();

        return (new EducationalContentResource($content))->detailed();
    }

    public function legal(string $document, SettingsService $settings): JsonResponse
    {
        $doc = LegalDocument::tryFrom($document);
        abort_if($doc === null, 404);
        $value = $settings->legal($doc);

        return response()->json(['data' => [
            'document' => $doc->value,
            'title' => $doc->title(),
            'version' => $value['version'],
            'body' => $value['body'],
        ]]);
    }
}
