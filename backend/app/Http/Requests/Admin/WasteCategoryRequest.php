<?php

namespace App\Http\Requests\Admin;

use App\Enums\HazardLevel;
use App\Http\Requests\ApiRequest;
use App\Models\WasteCategory;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;

class WasteCategoryRequest extends ApiRequest
{
    public function rules(): array
    {
        $category = $this->route('wasteCategory');
        $req = $category ? 'sometimes' : 'required';

        return [
            'name' => [$req, 'string', 'min:2', 'max:120'],
            'slug' => [$req, 'string', 'max:140', 'regex:/^[a-z0-9]+(-[a-z0-9]+)*$/', Rule::unique('waste_categories', 'slug')->ignore($category?->id)],
            'description' => ['sometimes', 'nullable', 'string', 'max:2000'],
            'disposal_guidance' => ['sometimes', 'nullable', 'string', 'max:5000'],
            'health_risk_notes' => ['sometimes', 'nullable', 'string', 'max:5000'],
            'hazard_level' => [$req, Rule::enum(HazardLevel::class)],
            'color_hex' => [$req, 'string', 'regex:/^#[0-9A-Fa-f]{6}$/'],
            'icon_key' => [$req, Rule::in(WasteCategory::ICON_KEYS)],
            'is_active' => ['sometimes', 'boolean'],
            'sort_order' => ['sometimes', 'integer', 'min:0', 'max:65535'],
        ];
    }

    protected function prepareForValidation(): void
    {
        if (! $this->has('slug') && $this->has('name') && ! $this->route('wasteCategory')) {
            $this->merge(['slug' => Str::slug((string) $this->input('name'))]);
        }
        if ($this->has('color_hex')) {
            $this->merge(['color_hex' => strtoupper((string) $this->input('color_hex'))]);
        }
    }

    public function attributes(): array
    {
        return [
            'name' => 'nome', 'slug' => 'identificador', 'disposal_guidance' => 'orientação de descarte',
            'health_risk_notes' => 'riscos à saúde', 'hazard_level' => 'periculosidade', 'color_hex' => 'cor', 'icon_key' => 'ícone',
        ];
    }
}
