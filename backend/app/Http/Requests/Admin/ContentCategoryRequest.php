<?php

namespace App\Http\Requests\Admin;

use App\Http\Requests\ApiRequest;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;

class ContentCategoryRequest extends ApiRequest
{
    public function rules(): array
    {
        $category = $this->route('contentCategory');
        $req = $category ? 'sometimes' : 'required';

        return [
            'name' => [$req, 'string', 'min:2', 'max:120'],
            'slug' => [$req, 'string', 'max:140', 'regex:/^[a-z0-9]+(-[a-z0-9]+)*$/', Rule::unique('content_categories', 'slug')->ignore($category?->id)],
            'description' => ['sometimes', 'nullable', 'string', 'max:2000'],
            'is_active' => ['sometimes', 'boolean'],
            'sort_order' => ['sometimes', 'integer', 'min:0', 'max:65535'],
        ];
    }

    protected function prepareForValidation(): void
    {
        if (! $this->has('slug') && $this->has('name') && ! $this->route('contentCategory')) {
            $this->merge(['slug' => Str::slug((string) $this->input('name'))]);
        }
    }

    public function attributes(): array
    {
        return ['name' => 'nome', 'slug' => 'identificador', 'sort_order' => 'ordem'];
    }
}
