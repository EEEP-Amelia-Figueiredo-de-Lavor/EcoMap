<?php

namespace App\Services;

use App\Exceptions\BusinessRuleException;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

/**
 * Places API (New) e Geocoding API, chamadas só pelo backend com a
 * chave de servidor. O Google é apenas ferramenta: nenhum dado de ponto vem dele.
 *
 * Sem chave do Google (ou com GEOCODING_PROVIDER=osm), usa o OpenStreetMap
 * (OsmGeocoder), com a mesma resposta. GEOCODING_PROVIDER=off desliga a busca.
 */
class GoogleMapsService
{
    private const BASE = 'https://maps.googleapis.com/maps/api';

    private const PLACES = 'https://places.googleapis.com/v1/places';

    public function __construct(private readonly OsmGeocoder $osm) {}

    /** Fornecedor em uso: google, osm ou off. */
    private function provider(): string
    {
        $configured = config('ecomap.geocoding.provider', 'auto');
        if ($configured === 'auto') {
            return config('ecomap.google.server_key') ? 'google' : 'osm';
        }

        return $configured;
    }

    private function ensureEnabled(): void
    {
        if ($this->provider() === 'off') {
            throw new BusinessRuleException('A busca de endereços ainda não está disponível. Ajuste a posição direto no mapa.', 'geocoding_unavailable', 503);
        }
    }

    /** @return array<string, ?string> */
    public function reverseGeocode(float $lat, float $lng): array
    {
        $this->ensureEnabled();
        if ($this->provider() === 'osm') {
            return $this->osm->reverseGeocode($lat, $lng);
        }

        $result = $this->get('/geocode/json', ['latlng' => "{$lat},{$lng}"]);
        $first = $result['results'][0] ?? null;

        return $first ? $this->address($first) : $this->emptyAddress();
    }

    /** @return list<array{place_id: string, description: string, main_text: ?string, secondary_text: ?string}> */
    public function autocomplete(string $input, ?string $sessionToken, ?float $lat, ?float $lng): array
    {
        $this->ensureEnabled();
        if ($this->provider() === 'osm') {
            return $this->osm->autocomplete($input, $lat, $lng);
        }

        $body = ['input' => $input, 'languageCode' => 'pt-BR', 'regionCode' => 'br', 'includedRegionCodes' => ['br']];
        if ($sessionToken) {
            $body['sessionToken'] = $sessionToken;
        }
        if ($lat !== null && $lng !== null) {
            $body['locationBias'] = ['circle' => ['center' => ['latitude' => $lat, 'longitude' => $lng], 'radius' => 50000]];
        }

        $result = $this->call(
            fn ($http) => $http->post(self::PLACES.':autocomplete', $body),
            'suggestions.placePrediction.placeId,suggestions.placePrediction.text,suggestions.placePrediction.structuredFormat',
        );

        return collect($result['suggestions'] ?? [])->pluck('placePrediction')->filter()->map(fn ($p) => [
            'place_id' => $p['placeId'],
            'description' => $p['text']['text'] ?? '',
            'main_text' => $p['structuredFormat']['mainText']['text'] ?? null,
            'secondary_text' => $p['structuredFormat']['secondaryText']['text'] ?? null,
        ])->take(8)->values()->all();
    }

    /** @return array<string, mixed> */
    public function placeDetails(string $placeId, ?string $sessionToken): array
    {
        $this->ensureEnabled();
        if (str_starts_with($placeId, OsmGeocoder::PLACE_PREFIX)) {
            return $this->osm->placeDetails($placeId);
        }

        $query = ['languageCode' => 'pt-BR', 'regionCode' => 'br'] + ($sessionToken ? ['sessionToken' => $sessionToken] : []);
        $result = $this->call(
            fn ($http) => $http->get(self::PLACES.'/'.rawurlencode($placeId), $query),
            'id,formattedAddress,location,addressComponents',
        );

        if (! isset($result['id'])) {
            throw new BusinessRuleException('Endereço não encontrado.', 'place_not_found', 404);
        }

        $address = $this->address([
            'formatted_address' => $result['formattedAddress'] ?? null,
            'address_components' => array_map(fn ($c) => [
                'long_name' => $c['longText'] ?? null,
                'short_name' => $c['shortText'] ?? null,
                'types' => $c['types'] ?? [],
            ], $result['addressComponents'] ?? []),
        ]);

        return array_merge($address, [
            'place_id' => $result['id'],
            'latitude' => $result['location']['latitude'] ?? null,
            'longitude' => $result['location']['longitude'] ?? null,
        ]);
    }

    /** Chamada às APIs novas do Google (Places API New): chave e campos no cabeçalho. */
    private function call(\Closure $request, string $fields): array
    {
        $key = config('ecomap.google.server_key');
        if (! $key) {
            throw new BusinessRuleException('A busca de endereços ainda não está disponível. Ajuste a posição direto no mapa.', 'geocoding_unavailable', 503);
        }

        try {
            $response = $request(Http::timeout(config('ecomap.google.timeout_seconds'))
                ->withHeaders(['X-Goog-Api-Key' => $key, 'X-Goog-FieldMask' => $fields]));
        } catch (\Throwable $e) {
            Log::warning('Falha ao chamar o Google Maps.', ['error' => $e::class]);
            throw new BusinessRuleException('Não foi possível buscar o endereço agora. Tente de novo em instantes.', 'geocoding_failed', 502);
        }

        if ($response->status() === 404) {
            return [];
        }
        if (! $response->ok()) {
            Log::warning('Resposta inesperada do Google Maps.', ['status' => $response->json('error.status'), 'http' => $response->status()]);
            throw new BusinessRuleException('Não foi possível buscar o endereço agora. Tente de novo em instantes.', 'geocoding_failed', 502);
        }

        return $response->json() ?? [];
    }

    private function get(string $path, array $params): array
    {
        $key = config('ecomap.google.server_key');
        if (! $key) {
            throw new BusinessRuleException('A busca de endereços ainda não está disponível. Ajuste a posição direto no mapa.', 'geocoding_unavailable', 503);
        }

        try {
            $response = Http::timeout(config('ecomap.google.timeout_seconds'))
                ->get(self::BASE.$path, array_merge($params, ['key' => $key, 'language' => 'pt-BR', 'region' => 'br']));
        } catch (\Throwable $e) {
            Log::warning('Falha ao chamar o Google Maps.', ['path' => $path, 'error' => $e->getMessage()]);
            throw new BusinessRuleException('Não foi possível buscar o endereço agora. Tente de novo em instantes.', 'geocoding_failed', 502);
        }

        $status = $response->json('status');
        if (! $response->ok() || ! in_array($status, ['OK', 'ZERO_RESULTS'], true)) {
            Log::warning('Resposta inesperada do Google Maps.', ['path' => $path, 'status' => $status, 'http' => $response->status()]);
            throw new BusinessRuleException('Não foi possível buscar o endereço agora. Tente de novo em instantes.', 'geocoding_failed', 502);
        }

        return $response->json() ?? [];
    }

    /** @return array<string, ?string> */
    private function address(array $result): array
    {
        $components = collect($result['address_components'] ?? []);
        $find = function (string $type, string $field = 'long_name') use ($components) {
            $c = $components->first(fn ($c) => in_array($type, $c['types'] ?? [], true));

            return $c[$field] ?? null;
        };

        return [
            'formatted_address' => $result['formatted_address'] ?? null,
            'street' => $find('route'),
            'number' => $find('street_number'),
            'neighborhood' => $find('sublocality_level_1') ?? $find('sublocality') ?? $find('neighborhood'),
            'city' => $find('administrative_area_level_2') ?? $find('locality'),
            'state' => $find('administrative_area_level_1', 'short_name'),
            'postal_code' => ($cep = $find('postal_code')) ? preg_replace('/\D/', '', $cep) : null,
        ];
    }

    /** @return array<string, ?string> */
    private function emptyAddress(): array
    {
        return array_fill_keys(['formatted_address', 'street', 'number', 'neighborhood', 'city', 'state', 'postal_code'], null);
    }
}
