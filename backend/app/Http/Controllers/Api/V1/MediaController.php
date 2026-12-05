<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\EducationalContent;
use Illuminate\Support\Facades\Storage;
use Symfony\Component\HttpFoundation\StreamedResponse;

/** Capas de conteúdo: armazenadas fora da pasta pública, servidas por URL assinada com expiração. */
class MediaController extends Controller
{
    public function cover(string $educationalContent): StreamedResponse
    {
        $content = EducationalContent::query()->where('uuid', $educationalContent)->firstOrFail();
        abort_unless($content->cover_storage_key && Storage::disk('local')->exists($content->cover_storage_key), 404);

        return Storage::disk('local')->response($content->cover_storage_key, null, [
            'Content-Type' => 'image/webp',
            'Cache-Control' => 'private, max-age=3600',
        ]);
    }
}
