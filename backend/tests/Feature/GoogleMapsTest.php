<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

class GoogleMapsTest extends TestCase
{
    private const PEDIDO = ['from' => ['lat' => -6.36, 'lng' => -39.30], 'to' => ['lat' => -6.37, 'lng' => -39.29], 'mode' => 'foot'];

    public function test_rota_pelo_backend_sem_expor_a_chave(): void
    {
        config(['ecomap.google.server_key' => 'chave-de-teste']);
        Http::fake(['routes.googleapis.com/*' => Http::response(['routes' => [[
            'distanceMeters' => 1500, 'duration' => '1100s',
            'polyline' => ['geoJsonLinestring' => ['coordinates' => [[-39.30, -6.36], [-39.29, -6.37]]]],
        ]]])]);

        $this->api('POST', 'routes', self::PEDIDO)->assertOk()
            ->assertJsonPath('data.meters', 1500)
            ->assertJsonPath('data.seconds', 1100)
            ->assertJsonPath('data.path.1', [-6.37, -39.29]);

        Http::assertSent(fn ($r) => $r->hasHeader('X-Goog-Api-Key', 'chave-de-teste') && $r['travelMode'] === 'WALK');
    }

    public function test_rota_sem_chave_sem_caminho_e_com_teto_diario(): void
    {
        config(['ecomap.google.server_key' => null]);
        $this->api('POST', 'routes', self::PEDIDO)->assertStatus(503)->assertJsonPath('code', 'routing_unavailable');

        config(['ecomap.google.server_key' => 'chave-de-teste', 'ecomap.google.routes_daily_limit' => 2]);
        Http::fake(['routes.googleapis.com/*' => Http::response([])]);
        $this->api('POST', 'routes', self::PEDIDO)->assertStatus(404)->assertJsonPath('code', 'route_not_found');
        $this->api('POST', 'routes', self::PEDIDO)->assertStatus(429);
    }

    public function test_busca_e_detalhe_de_endereco_na_places_api_nova(): void
    {
        config(['ecomap.google.server_key' => 'chave-de-teste', 'ecomap.geocoding.provider' => 'auto']);
        Http::fake([
            'places.googleapis.com/v1/places:autocomplete' => Http::response(['suggestions' => [['placePrediction' => [
                'placeId' => 'ChIJexemplo123', 'text' => ['text' => 'Rua de Exemplo, Iguatu'],
                'structuredFormat' => ['mainText' => ['text' => 'Rua de Exemplo'], 'secondaryText' => ['text' => 'Iguatu']],
            ]]]]),
            'places.googleapis.com/v1/places/*' => Http::response([
                'id' => 'ChIJexemplo123', 'formattedAddress' => 'Rua de Exemplo, 10, Iguatu - CE',
                'location' => ['latitude' => -6.36, 'longitude' => -39.3],
                'addressComponents' => [
                    ['longText' => 'Rua de Exemplo', 'shortText' => 'R. de Exemplo', 'types' => ['route']],
                    ['longText' => 'Ceará', 'shortText' => 'CE', 'types' => ['administrative_area_level_1']],
                ],
            ]),
        ]);
        $this->loginAs(User::factory()->create());

        $this->api('GET', 'places/autocomplete?q=Rua de Exemplo')->assertOk()
            ->assertJsonPath('data.0.place_id', 'ChIJexemplo123')
            ->assertJsonPath('data.0.main_text', 'Rua de Exemplo');
        $this->api('GET', 'places/ChIJexemplo123')->assertOk()
            ->assertJsonPath('data.street', 'Rua de Exemplo')
            ->assertJsonPath('data.state', 'CE')
            ->assertJsonPath('data.latitude', -6.36);
    }
}
