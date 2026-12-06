<?php

namespace App\Services;

use App\Exceptions\BusinessRuleException;
use Illuminate\Http\Client\Response;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Str;

/**
 * Endereços pelo OpenStreetMap, sem chave: Nominatim (endereço de uma
 * coordenada e detalhes de um lugar) e Photon (sugestões enquanto a pessoa
 * digita, que o Nominatim público não permite).
 *
 * Os servidores públicos são para uso leve: exigem um User-Agent que
 * identifique o app e no máximo ~1 pedido por segundo. O limite por usuário
 * fica no `throttle:geocoding` das rotas, e o endereço de cada coordenada é
 * guardado em cache. Em produção, aponte NOMINATIM_URL/PHOTON_URL para
 * instâncias próprias ou um provedor com plano.
 *
 * Devolve exatamente o mesmo formato do GoogleMapsService.
 */
class OsmGeocoder
{
    /** Prefixo dos `place_id` vindos do OSM (o Google usa outro formato). */
    public const PLACE_PREFIX = 'osmplace_';

    /** @return array<string, ?string> */
    public function reverseGeocode(float $lat, float $lng): array
    {
        $key = sprintf('osm-reverse:%.5f,%.5f', $lat, $lng);

        return Cache::remember($key, now()->addDay(), function () use ($lat, $lng) {
            $json = $this->get(config('ecomap.geocoding.nominatim_url').'/reverse', [
                'format' => 'jsonv2',
                'lat' => $lat,
                'lon' => $lng,
                'zoom' => 18,
                'addressdetails' => 1,
            ]);

            return isset($json['address']) ? $this->address($json['address']) : $this->emptyAddress();
        });
    }

    /** @return list<array{place_id: string, description: string, main_text: ?string, secondary_text: ?string}> */
    public function autocomplete(string $input, ?float $lat, ?float $lng): array
    {
        $params = [
            'q' => $input,
            'limit' => 15,
            // Brasil inteiro (oeste, sul, leste, norte).
            'bbox' => '-74.0,-34.0,-34.0,5.5',
        ];
        if ($lat !== null && $lng !== null) {
            $params['lat'] = $lat;
            $params['lon'] = $lng;
        }

        $json = $this->get(config('ecomap.geocoding.photon_url').'/api/', $params);

        return collect($json['features'] ?? [])
            ->filter(fn ($f) => strtoupper($f['properties']['countrycode'] ?? '') === 'BR'
                && isset($f['properties']['osm_type'], $f['properties']['osm_id']))
            ->map(function ($f) {
                $p = $f['properties'];
                $main = $p['name'] ?? trim(($p['street'] ?? '').' '.($p['housenumber'] ?? '')) ?: null;
                if ($main !== null && isset($p['street'], $p['housenumber']) && ! isset($p['name'])) {
                    $main = $p['street'].', '.$p['housenumber'];
                }
                $secondary = collect([
                    $p['district'] ?? $p['locality'] ?? null,
                    $p['city'] ?? null,
                    $this->stateCode($p['state'] ?? null) ?? ($p['state'] ?? null),
                ])->filter()->unique()->implode(', ') ?: null;

                return [
                    'place_id' => self::PLACE_PREFIX.strtoupper($p['osm_type']).$p['osm_id'],
                    'description' => collect([$main, $secondary])->filter()->implode(', '),
                    'main_text' => $main,
                    'secondary_text' => $secondary,
                ];
            })
            ->unique('description')
            ->take(8)
            ->values()
            ->all();
    }

    /** @return array<string, mixed> */
    public function placeDetails(string $placeId): array
    {
        $osmId = substr($placeId, strlen(self::PLACE_PREFIX));
        if (preg_match('/^[NWR]\d+$/', $osmId) !== 1) {
            throw new BusinessRuleException('Endereço não encontrado.', 'place_not_found', 404);
        }

        $json = $this->get(config('ecomap.geocoding.nominatim_url').'/lookup', [
            'osm_ids' => $osmId,
            'format' => 'jsonv2',
            'addressdetails' => 1,
        ]);
        $first = $json[0] ?? null;
        if (! $first || ! isset($first['lat'], $first['lon'])) {
            throw new BusinessRuleException('Endereço não encontrado.', 'place_not_found', 404);
        }

        return array_merge($this->address($first['address'] ?? []), [
            'place_id' => $placeId,
            'latitude' => (float) $first['lat'],
            'longitude' => (float) $first['lon'],
        ]);
    }

    private function get(string $url, array $params): array
    {
        try {
            /** @var Response $response */
            $response = Http::timeout(config('ecomap.geocoding.timeout_seconds'))
                ->withHeaders([
                    'User-Agent' => config('ecomap.geocoding.user_agent'),
                    'Accept-Language' => 'pt-BR,pt',
                ])
                ->get($url, $params);
        } catch (\Throwable $e) {
            Log::warning('Falha ao chamar o geocodificador do OSM.', ['url' => $url, 'error' => $e->getMessage()]);
            throw new BusinessRuleException('Não foi possível buscar o endereço agora. Tente de novo em instantes.', 'geocoding_failed', 502);
        }

        if (! $response->ok()) {
            Log::warning('Resposta inesperada do geocodificador do OSM.', ['url' => $url, 'http' => $response->status()]);
            throw new BusinessRuleException('Não foi possível buscar o endereço agora. Tente de novo em instantes.', 'geocoding_failed', 502);
        }

        return $response->json() ?? [];
    }

    /**
     * Endereço do Nominatim → formato do EcoMap.
     *
     * @return array<string, ?string>
     */
    private function address(array $a): array
    {
        $street = $a['road'] ?? $a['pedestrian'] ?? $a['footway'] ?? $a['path'] ?? null;
        $number = $a['house_number'] ?? null;
        $neighborhood = $a['suburb'] ?? $a['neighbourhood'] ?? $a['quarter'] ?? $a['city_district'] ?? null;
        $city = $a['city'] ?? $a['town'] ?? $a['village'] ?? $a['municipality'] ?? null;
        $state = $this->stateCode($a['ISO3166-2-lvl4'] ?? null) ?? $this->stateCode($a['state'] ?? null);
        $cep = isset($a['postcode']) ? preg_replace('/\D/', '', $a['postcode']) : null;

        $line = collect([$street ? $street.($number ? ', '.$number : '') : null, $neighborhood])->filter()->implode(' - ');
        $place = collect([$city, $state])->filter()->implode(' - ');

        return [
            'formatted_address' => collect([$line, $place])->filter()->implode(', ') ?: null,
            'street' => $street,
            'number' => $number,
            'neighborhood' => $neighborhood,
            'city' => $city,
            'state' => $state,
            'postal_code' => $cep !== null && strlen($cep) === 8 ? $cep : null,
        ];
    }

    /** "BR-CE" ou "Ceará" → "CE". */
    private function stateCode(?string $value): ?string
    {
        if ($value === null || $value === '') {
            return null;
        }
        if (preg_match('/^BR-([A-Z]{2})$/', $value, $m) === 1) {
            return $m[1];
        }

        $names = [
            'acre' => 'AC', 'alagoas' => 'AL', 'amapa' => 'AP', 'amazonas' => 'AM', 'bahia' => 'BA',
            'ceara' => 'CE', 'distrito federal' => 'DF', 'espirito santo' => 'ES', 'goias' => 'GO',
            'maranhao' => 'MA', 'mato grosso' => 'MT', 'mato grosso do sul' => 'MS', 'minas gerais' => 'MG',
            'para' => 'PA', 'paraiba' => 'PB', 'parana' => 'PR', 'pernambuco' => 'PE', 'piaui' => 'PI',
            'rio de janeiro' => 'RJ', 'rio grande do norte' => 'RN', 'rio grande do sul' => 'RS',
            'rondonia' => 'RO', 'roraima' => 'RR', 'santa catarina' => 'SC', 'sao paulo' => 'SP',
            'sergipe' => 'SE', 'tocantins' => 'TO',
        ];
        $plain = strtolower(trim(Str::ascii($value)));

        return $names[$plain] ?? null;
    }

    /** @return array<string, ?string> */
    private function emptyAddress(): array
    {
        return array_fill_keys(['formatted_address', 'street', 'number', 'neighborhood', 'city', 'state', 'postal_code'], null);
    }
}
