<?php

namespace App\Services;

use App\Exceptions\BusinessRuleException;
use App\Models\ContentCategory;
use App\Models\User;

class ContentCategoryService
{
    public function __construct(private readonly AdminActivityLogger $audit) {}

    public function create(User $admin, array $data): ContentCategory
    {
        $category = ContentCategory::query()->create($data);
        $this->audit->log($admin, 'content_category.created', $category, $category->only(array_keys($data)));

        return $category;
    }

    public function update(User $admin, ContentCategory $category, array $data): ContentCategory
    {
        $before = $category->only(array_keys($data));
        $category->fill($data)->save();
        $this->audit->log($admin, 'content_category.updated', $category, AdminActivityLogger::diff($before, $category->only(array_keys($data))));

        return $category;
    }

    public function delete(User $admin, ContentCategory $category): void
    {
        if ($category->contents()->withTrashed()->exists()) {
            throw new BusinessRuleException('Esta categoria tem conteúdos vinculados. Desative-a em vez de excluir.', 'category_in_use', 409);
        }
        $this->audit->log($admin, 'content_category.deleted', $category, ['name' => $category->name]);
        $category->delete();
    }
}
