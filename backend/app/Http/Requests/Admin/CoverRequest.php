<?php

namespace App\Http\Requests\Admin;

use App\Http\Requests\ApiRequest;

/** Capa: JPEG, PNG ou WebP, tipo conferido pelo conteúdo (mimetypes), sem SVG. */
class CoverRequest extends ApiRequest
{
    public function rules(): array
    {
        return [
            'cover' => ['required', 'file', 'mimetypes:image/jpeg,image/png,image/webp', 'max:'.config('ecomap.uploads.max_kilobytes'),
                'dimensions:min_width=200,min_height=100,max_width=8000,max_height=8000'],
        ];
    }

    public function attributes(): array
    {
        return ['cover' => 'imagem de capa'];
    }
}
