<?php

namespace App\Services;

use App\Exceptions\BusinessRuleException;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

/**
 * Caminho até um ponto de coleta pela Routes API do Google. A chave fica só no
 * servidor. Nenhuma posição é gravada nem registrada em log.
 */
class GoogleRoutesService
{
    private const URL = 'https://routes.googleapis.com/directions/v2:computeRoutes';

    private const MODES = ['foot' => 'WALK', 'bike' => 'BICYCLE', 'car' => 'DRIVE'];

    /**
     * @param  array{float, float}  $from  latitude, longitude
     * @param  array{float, float}  $to  latitude, longitude
     * @return array{path: list<array{float, float}>, meters: int, seconds: int}
     */
    public function route(array $from, array $to, string $mode): array
    {
        $key = config('ecomap.google.server_key');
        if (! $key) {
            throw new BusinessRuleException('O cálculo de rotas ainda não está disponível.', 'routing_unavailable', 503);
        }

        $point = fn (array $p) => ['location' => ['latLng' => ['latitude' => $p[0], 'longitude' => $p[1]]]];

        try {
            $response = Http::timeout(config('ecomap.google.timeout_seconds'))
                ->withHeaders([
                    'X-Goog-Api-Key' => $key,
                    'X-Goog-FieldMask' => 'routes.distanceMeters,routes.duration,routes.polyline.geoJsonLinestring',
                ])
                ->post(self::URL, [
                    'origin' => $point($from),
                    'destination' => $point($to),
                    'travelMode' => self::MODES[$mode],
                    'polylineEncoding' => 'GEO_JSON_LINESTRING',
                    'languageCode' => 'pt-BR',
                ]);
        } catch (\Throwable $e) {
            Log::warning('Falha ao chamar a Routes API.', ['error' => $e::class]);
            throw $this->failed();
        }

        if (! $response->ok()) {
            Log::warning('Resposta inesperada da Routes API.', ['status' => $response->json('error.status'), 'http' => $response->status()]);
            throw $this->failed();
        }

        $route = $response->json('routes.0');
        $coordinates = $route['polyline']['geoJsonLinestring']['coordinates'] ?? [];
        if (! $coordinates) {
            throw new BusinessRuleException('Não encontramos um caminho até este ponto.', 'route_not_found', 404);
        }

        return [
            // GeoJSON vem como [longitude, latitude].
            'path' => array_map(fn ($c) => [(float) $c[1], (float) $c[0]], $coordinates),
            'meters' => (int) ($route['distanceMeters'] ?? 0),
            'seconds' => (int) rtrim((string) ($route['duration'] ?? '0s'), 's'),
        ];
    }

    private function failed(): BusinessRuleException
    {
        return new BusinessRuleException('Não foi possível calcular a rota agora. Tente de novo em instantes.', 'routing_failed', 502);
    }
}
