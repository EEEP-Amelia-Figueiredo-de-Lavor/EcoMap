<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Services\GoogleRoutesService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class RouteController extends Controller
{
    /** POST para que a posição da pessoa não apareça nos logs de acesso. */
    public function store(Request $request, GoogleRoutesService $routes): JsonResponse
    {
        $data = $request->validate([
            'from.lat' => ['required', 'numeric', 'between:-90,90'],
            'from.lng' => ['required', 'numeric', 'between:-180,180'],
            'to.lat' => ['required', 'numeric', 'between:-90,90'],
            'to.lng' => ['required', 'numeric', 'between:-180,180'],
            'mode' => ['required', 'in:foot,bike,car'],
        ]);

        return response()->json(['data' => $routes->route(
            [(float) $data['from']['lat'], (float) $data['from']['lng']],
            [(float) $data['to']['lat'], (float) $data['to']['lng']],
            $data['mode'],
        )]);
    }
}
