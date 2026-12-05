<?php

namespace App\Services;

use App\Enums\ContentStatus;
use App\Exceptions\BusinessRuleException;
use App\Models\EducationalContent;
use App\Models\User;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

class EducationalContentService
{
    public function __construct(
        private readonly AdminActivityLogger $audit,
        private readonly ImageService $images,
    ) {}

    public function create(User $admin, array $data): EducationalContent
    {
        $content = new EducationalContent($data);
        $content->slug = $this->uniqueSlug($data['slug'] ?? $data['title']);
        $content->reading_time_minutes ??= $this->readingTime($data['body']);
        $content->status = ContentStatus::Draft;
        $content->created_by_user_id = $admin->id;
        $content->updated_by_user_id = $admin->id;
        $content->save();

        $this->audit->log($admin, 'educational_content.created', $content, ['title' => $content->title, 'status' => 'draft']);

        return $content;
    }

    public function update(User $admin, EducationalContent $content, array $data): EducationalContent
    {
        $fields = array_keys($data);
        $before = $content->only($fields);

        $content->fill($data);
        if (isset($data['slug']) && $data['slug'] !== $content->getOriginal('slug')) {
            $content->slug = $this->uniqueSlug($data['slug'], $content->id);
        }
        if (isset($data['body']) && ! isset($data['reading_time_minutes'])) {
            $content->reading_time_minutes = $this->readingTime($data['body']);
        }
        if ($content->status === ContentStatus::Published) {
            $this->ensurePublishable($content);
        }
        $content->updated_by_user_id = $admin->id;
        $content->save();

        $after = $content->only($fields);
        unset($before['body'], $after['body']);
        $changes = AdminActivityLogger::diff($before, $after);
        if (isset($data['body'])) {
            $changes['body'] = ['old' => '(texto anterior)', 'new' => '(texto alterado)'];
        }
        $this->audit->log($admin, 'educational_content.updated', $content, $changes);

        return $content;
    }

    public function changeStatus(User $admin, EducationalContent $content, ContentStatus $status): EducationalContent
    {
        $from = $content->status;
        if ($from === $status) {
            return $content;
        }

        if ($status === ContentStatus::Published) {
            $this->ensurePublishable($content);
            $content->published_at ??= now();
        }

        $content->status = $status;
        $content->updated_by_user_id = $admin->id;
        $content->save();

        $this->audit->log($admin, 'educational_content.status_changed', $content, ['status' => ['old' => $from->value, 'new' => $status->value]]);

        return $content;
    }

    public function setCover(User $admin, EducationalContent $content, UploadedFile $file): EducationalContent
    {
        $old = $content->cover_storage_key;
        $content->cover_storage_key = $this->images->storeCover($file);
        $content->updated_by_user_id = $admin->id;
        $content->save();
        $this->images->delete($old);

        $this->audit->log($admin, 'educational_content.cover_updated', $content);

        return $content;
    }

    public function removeCover(User $admin, EducationalContent $content): EducationalContent
    {
        $this->images->delete($content->cover_storage_key);
        $content->cover_storage_key = null;
        $content->save();
        $this->audit->log($admin, 'educational_content.cover_removed', $content);

        return $content;
    }

    public function delete(User $admin, EducationalContent $content): void
    {
        $this->audit->log($admin, 'educational_content.deleted', $content, ['title' => $content->title]);
        $content->delete();
    }

    /** Publicar exige fonte e corpo; links do Markdown só em https. */
    private function ensurePublishable(EducationalContent $content): void
    {
        if (! $content->source_reference || trim($content->source_reference) === '') {
            throw new BusinessRuleException('Informe a fonte antes de publicar.', 'source_required', 422, [
                'errors' => ['source_reference' => ['Informe a fonte antes de publicar.']],
            ]);
        }
        if (! $content->category?->is_active) {
            throw new BusinessRuleException('A categoria deste conteúdo está desativada.', 'category_inactive');
        }
    }

    /** Valida os links do Markdown (apenas https) e a ausência de HTML bruto. */
    public static function validateMarkdown(string $body, string $field = 'body'): void
    {
        if (preg_match('/<\s*[a-zA-Z!\/]/', $body)) {
            throw ValidationException::withMessages([$field => 'O texto não pode conter HTML. Use apenas Markdown.']);
        }

        preg_match_all('/\]\(\s*([^)\s]+)/', $body, $links);
        preg_match_all('/<?(\b[a-z][a-z0-9+.-]*:\/\/[^\s)>]+)/i', $body, $bare);
        foreach (array_merge($links[1], $bare[1]) as $url) {
            if (! str_starts_with(mb_strtolower($url), 'https://') && ! str_starts_with($url, '#')) {
                throw ValidationException::withMessages([$field => "Use apenas links https (encontrado: {$url})."]);
            }
        }
    }

    private function readingTime(string $body): int
    {
        return max(1, (int) ceil(str_word_count(strip_tags($body), 0, 'áàâãéêíóôõúçÁÀÂÃÉÊÍÓÔÕÚÇ') / 200));
    }

    private function uniqueSlug(string $source, ?int $ignoreId = null): string
    {
        $base = Str::slug($source) ?: 'conteudo';
        $base = Str::limit($base, 200, '');
        $slug = $base;
        $i = 2;
        while (EducationalContent::withTrashed()->where('slug', $slug)->when($ignoreId, fn ($q) => $q->whereKeyNot($ignoreId))->exists()) {
            $slug = "{$base}-{$i}";
            $i++;
        }

        return $slug;
    }
}
