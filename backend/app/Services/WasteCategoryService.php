<?php

namespace App\Services;

use App\Exceptions\BusinessRuleException;
use App\Models\User;
use App\Models\WasteCategory;
use Illuminate\Support\Facades\DB;

class WasteCategoryService
{
    public function __construct(private readonly AdminActivityLogger $audit) {}

    public function create(User $admin, array $data): WasteCategory
    {
        $data['sort_order'] ??= (int) WasteCategory::query()->max('sort_order') + 1;
        $category = WasteCategory::query()->create($data);
        $this->audit->log($admin, 'waste_category.created', $category, $category->only(array_keys($data)));

        return $category;
    }

    public function update(User $admin, WasteCategory $category, array $data): WasteCategory
    {
        $before = $category->only(array_keys($data));
        $category->fill($data)->save();
        $this->audit->log($admin, 'waste_category.updated', $category, AdminActivityLogger::diff(
            array_map(fn ($v) => $v instanceof \BackedEnum ? $v->value : $v, $before),
            array_map(fn ($v) => $v instanceof \BackedEnum ? $v->value : $v, $category->only(array_keys($data))),
        ));

        return $category;
    }

    /** Categoria com pontos vinculados só pode ser desativada. */
    public function delete(User $admin, WasteCategory $category): void
    {
        if ($category->collectionPoints()->withTrashed()->exists()) {
            throw new BusinessRuleException('Esta categoria tem pontos vinculados. Desative-a em vez de excluir.', 'category_in_use', 409);
        }
        $this->audit->log($admin, 'waste_category.deleted', $category, ['name' => $category->name]);
        $category->delete();
    }

    /** @param list<string> $uuids */
    public function reorder(User $admin, array $uuids): void
    {
        DB::transaction(function () use ($uuids) {
            foreach (array_values($uuids) as $position => $uuid) {
                WasteCategory::query()->where('uuid', $uuid)->update(['sort_order' => $position + 1]);
            }
        });
        $this->audit->log($admin, 'waste_category.reordered', 'waste_categories', ['order' => $uuids]);
    }
}
