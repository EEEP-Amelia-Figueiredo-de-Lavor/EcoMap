<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Services\GoogleMapsService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/** Endereços e geocodificação via backend (chave de servidor, com limite). */
class GeocodingController extends Controller
{
    public function __construct(private readonly GoogleMapsService $google) {}

    public function reverse(Request $request): JsonResponse
    {
        $data = $request->validate([
            'lat' => ['required', 'numeric', 'between:-90,90'],
            'lng' => ['required', 'numeric', 'between:-180,180'],
        ]);

        return response()->json(['data' => $this->google->reverseGeocode((float) $data['lat'], (float) $data['lng'])]);
    }

    public function autocomplete(Request $request): JsonResponse
    {
        $data = $request->validate([
            'q' => ['required', 'string', 'min:3', 'max:150'],
            'session' => ['sometimes', 'nullable', 'string', 'max:64', 'alpha_dash'],
            'lat' => ['sometimes', 'nullable', 'numeric', 'between:-90,90'],
            'lng' => ['sometimes', 'nullable', 'numeric', 'between:-180,180'],
        ]);

        return response()->json(['data' => $this->google->autocomplete(
            $data['q'], $data['session'] ?? null,
            isset($data['lat']) ? (float) $data['lat'] : null,
            isset($data['lng']) ? (float) $data['lng'] : null,
        )]);
    }

    public function place(Request $request, string $placeId): JsonResponse
    {
        abort_unless(preg_match('/^[A-Za-z0-9_\-]{10,255}$/', $placeId) === 1, 404);
        $request->validate(['session' => ['sometimes', 'nullable', 'string', 'max:64', 'alpha_dash']]);

        return response()->json(['data' => $this->google->placeDetails($placeId, $request->input('session'))]);
    }
}
