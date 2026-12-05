<?php

namespace App\Http\Requests\Admin;

use App\Http\Requests\ApiRequest;
use App\Models\ContentCategory;
use App\Services\EducationalContentService;
use Illuminate\Validation\ValidationException;
use Illuminate\Validation\Validator;

class EducationalContentRequest extends ApiRequest
{
    public function rules(): array
    {
        $req = $this->route('educationalContent') ? 'sometimes' : 'required';

        return [
            'content_category' => [$req, 'string', 'exists:content_categories,slug'],
            'title' => [$req, 'string', 'min:3', 'max:200'],
            'slug' => ['sometimes', 'nullable', 'string', 'max:200', 'regex:/^[a-z0-9]+(-[a-z0-9]+)*$/'],
            'summary' => ['sometimes', 'nullable', 'string', 'max:500'],
            'body' => [$req, 'string', 'min:20', 'max:100000'],
            'source_reference' => ['sometimes', 'nullable', 'string', 'max:500'],
            'reading_time_minutes' => ['sometimes', 'nullable', 'integer', 'min:1', 'max:600'],
        ];
    }

    public function after(): array
    {
        return [function (Validator $validator) {
            if ($this->filled('body') && ! $validator->errors()->has('body')) {
                try {
                    EducationalContentService::validateMarkdown((string) $this->input('body'));
                } catch (ValidationException $e) {
                    $validator->errors()->add('body', $e->errors()['body'][0]);
                }
            }
        }];
    }

    public function attributes(): array
    {
        return [
            'content_category' => 'categoria', 'title' => 'título', 'summary' => 'resumo', 'body' => 'texto',
            'source_reference' => 'fonte', 'reading_time_minutes' => 'tempo de leitura',
        ];
    }

    /** @return array<string, mixed> */
    public function contentData(): array
    {
        $data = $this->safe()->except('content_category');
        if ($this->filled('content_category')) {
            $data['content_category_id'] = ContentCategory::query()->where('slug', $this->input('content_category'))->value('id');
        }

        return $data;
    }
}
