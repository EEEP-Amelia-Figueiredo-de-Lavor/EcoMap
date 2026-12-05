<?php

namespace App\Support;

use Illuminate\Http\Request;

final class Pagination
{
    /** Tamanho de página com limite máximo, para impedir extração em massa. */
    public static function perPage(Request $request): int
    {
        $value = (int) $request->query('per_page', config('ecomap.pagination.default'));

        return max(1, min(config('ecomap.pagination.max'), $value));
    }
}
