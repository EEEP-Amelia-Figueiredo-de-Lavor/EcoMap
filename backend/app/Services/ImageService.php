<?php

namespace App\Services;

use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Intervention\Image\Drivers\Gd\Driver;
use Intervention\Image\ImageManager;

/**
 * Uploads de imagem: tipo conferido pelo conteúdo (não pela extensão),
 * reprocessamento no servidor (remove EXIF, inclusive GPS), nome aleatório e
 * armazenamento fora da pasta pública.
 */
class ImageService
{
    public const ALLOWED_MIME = ['image/jpeg', 'image/png', 'image/webp'];

    public function storeCover(UploadedFile $file): string
    {
        $manager = new ImageManager(new Driver);
        $image = $manager->read($file->getRealPath());

        $max = config('ecomap.uploads.max_dimension_px');
        $image->scaleDown(width: $max, height: $max);

        $path = 'covers/'.Str::random(40).'.webp';
        Storage::disk('local')->put($path, (string) $image->toWebp(82));

        return $path;
    }

    public function delete(?string $path): void
    {
        if ($path) {
            Storage::disk('local')->delete($path);
        }
    }
}
