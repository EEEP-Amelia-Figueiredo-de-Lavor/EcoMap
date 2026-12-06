<?php

namespace Tests\Feature;

use App\Enums\CollectionPointStatus;
use App\Models\AppSetting;
use App\Models\CollectionPoint;
use App\Models\User;
use App\Models\WasteCategory;
use App\Services\SettingsService;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

class SuggestionTest extends TestCase
{
    private function payload(array $override = []): array
    {
        $category = WasteCategory::query()->where('slug', 'eletronicos-e-recarregaveis')->firstOrFail();

        return array_merge([
            'name' => '[EXEMPLO] Mercado do bairro',
            'point_type' => 'retail',
            'street' => 'Rua de Exemplo', 'number' => '10', 'city' => 'Cidade de Exemplo', 'state' => 'ex',
            'postal_code' => '63500-000',
            'latitude' => -6.36, 'longitude' => -39.30,
            'categories' => [['uuid' => $category->uuid, 'conditions' => 'Só pilhas pequenas']],
            'schedules' => [
                ['weekday' => 1, 'opens_at' => '08:00', 'closes_at' => '12:00'],
                ['weekday' => 1, 'opens_at' => '14:00', 'closes_at' => '18:00'],
            ],
        ], $override);
    }

    public function test_sugestao_entra_pendente_e_nao_aparece_no_mapa(): void
    {
        $user = User::factory()->create();
        $response = $this->loginAs($user)->api('POST', 'me/collection-point-suggestions', $this->payload())->assertCreated()
            ->assertJsonPath('data.status.value', 'pending')
            ->assertJsonPath('data.status.label', 'Em avaliação')
            ->assertJsonPath('data.address.state', 'EX')
            ->assertJsonPath('data.address.postal_code', '63500000')
            ->assertJsonCount(2, 'data.schedules');

        $point = CollectionPoint::query()->where('uuid', $response->json('data.uuid'))->firstOrFail();
        $this->assertSame($user->id, $point->submitted_by_user_id);

        $this->logoutClient()->api('GET', 'collection-points?bbox=-6.40,-39.35,-6.30,-39.25')->assertOk()->assertJsonCount(0, 'data');
    }

    public function test_status_vem_do_servidor_e_nao_da_requisicao(): void
    {
        $user = User::factory()->create();
        $response = $this->loginAs($user)->api('POST', 'me/collection-point-suggestions', $this->payload(['status' => 'active']))->assertCreated();
        $this->assertSame('pending', $response->json('data.status.value'));
    }

    public function test_exige_email_verificado(): void
    {
        $user = User::factory()->unverified()->create();
        $this->loginAs($user)->api('POST', 'me/collection-point-suggestions', $this->payload())
            ->assertForbidden()->assertJsonPath('code', 'email_not_verified');
    }

    public function test_horarios_sobrepostos_sao_recusados(): void
    {
        $user = User::factory()->create();
        $this->loginAs($user)->api('POST', 'me/collection-point-suggestions', $this->payload(['schedules' => [
            ['weekday' => 2, 'opens_at' => '08:00', 'closes_at' => '12:00'],
            ['weekday' => 2, 'opens_at' => '11:00', 'closes_at' => '13:00'],
        ]]))->assertUnprocessable()->assertJsonValidationErrors('schedules');
        $this->assertSame(0, CollectionPoint::query()->count());
    }

    public function test_limite_diario_configuravel(): void
    {
        app(SettingsService::class)->update(['points.max_suggestions_per_day' => 2], null);
        $user = User::factory()->create();
        $this->loginAs($user);

        $this->api('POST', 'me/collection-point-suggestions', $this->payload())->assertCreated();
        $this->api('POST', 'me/collection-point-suggestions', $this->payload())->assertCreated();
        $this->api('POST', 'me/collection-point-suggestions', $this->payload())
            ->assertStatus(429)->assertJsonPath('message', 'Você já enviou o máximo de sugestões por hoje. Tente amanhã.');
        $this->assertSame(2, (int) AppSetting::query()->find('points.max_suggestions_per_day')->value);
    }

    public function test_minhas_sugestoes_mostra_motivo_e_protege_contra_idor(): void
    {
        $user = User::factory()->create();
        $other = User::factory()->create();
        $mine = CollectionPoint::factory()->pending($user)->create();
        $theirs = CollectionPoint::factory()->pending($other)->create();

        $mine->status = CollectionPointStatus::Rejected;
        $mine->save();
        $mine->reviews()->create([
            'reviewer_user_id' => $other->id, 'previous_status' => 'pending', 'new_status' => 'rejected',
            'reason_code' => 'duplicate', 'comment' => 'Este local já está no mapa.',
        ]);

        $this->loginAs($user);
        $this->api('GET', 'me/collection-point-suggestions')->assertOk()->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.status.label', 'Recusado')
            ->assertJsonPath('data.0.rejection.comment', 'Este local já está no mapa.')
            ->assertJsonPath('data.0.rejection.reason', 'Local duplicado');

        $this->api('GET', 'me/collection-point-suggestions/'.$mine->uuid)->assertOk();
        $this->api('GET', 'me/collection-point-suggestions/'.$theirs->uuid)->assertForbidden();
    }

    public function test_geocodificacao_reversa_pelo_backend(): void
    {
        config(['ecomap.google.server_key' => 'chave-de-teste']);
        Http::fake([
            'maps.googleapis.com/maps/api/geocode/*' => Http::response(['status' => 'OK', 'results' => [[
                'formatted_address' => 'Rua de Exemplo, 10 - Cidade de Exemplo',
                'address_components' => [
                    ['long_name' => 'Rua de Exemplo', 'short_name' => 'R. de Exemplo', 'types' => ['route']],
                    ['long_name' => '10', 'short_name' => '10', 'types' => ['street_number']],
                    ['long_name' => 'Cidade de Exemplo', 'short_name' => 'Cidade', 'types' => ['administrative_area_level_2']],
                    ['long_name' => 'Estado', 'short_name' => 'EX', 'types' => ['administrative_area_level_1']],
                    ['long_name' => '63500-000', 'short_name' => '63500-000', 'types' => ['postal_code']],
                ],
            ]]]),
        ]);

        $user = User::factory()->create();
        $this->loginAs($user)->api('GET', 'geocoding/reverse?lat=-6.36&lng=-39.3')->assertOk()
            ->assertJsonPath('data.street', 'Rua de Exemplo')
            ->assertJsonPath('data.state', 'EX')
            ->assertJsonPath('data.postal_code', '63500000');

        Http::assertSent(fn ($request) => str_contains($request->url(), 'key=chave-de-teste'));
    }

    public function test_geocodificacao_exige_login_e_informa_quando_desligada(): void
    {
        $this->api('GET', 'geocoding/reverse?lat=-6.36&lng=-39.3')->assertUnauthorized();

        config(['ecomap.geocoding.provider' => 'off']);
        $user = User::factory()->create();
        $this->loginAs($user)->api('GET', 'places/autocomplete?q=Rua de Exemplo')
            ->assertStatus(503)->assertJsonPath('code', 'geocoding_unavailable');
    }

    public function test_sem_chave_do_google_usa_o_openstreetmap_no_endereco_do_mapa(): void
    {
        config(['ecomap.google.server_key' => null]);
        Http::fake([
            'nominatim.openstreetmap.org/reverse*' => Http::response([
                'address' => [
                    'road' => 'Rua de Exemplo',
                    'house_number' => '10',
                    'suburb' => 'Bairro de Exemplo',
                    'city' => 'Cidade de Exemplo',
                    'state' => 'Ceará',
                    'ISO3166-2-lvl4' => 'BR-CE',
                    'postcode' => '63500-000',
                ],
            ]),
        ]);

        $user = User::factory()->create();
        $this->loginAs($user)->api('GET', 'geocoding/reverse?lat=-6.36&lng=-39.3')->assertOk()
            ->assertJsonPath('data.street', 'Rua de Exemplo')
            ->assertJsonPath('data.number', '10')
            ->assertJsonPath('data.neighborhood', 'Bairro de Exemplo')
            ->assertJsonPath('data.city', 'Cidade de Exemplo')
            ->assertJsonPath('data.state', 'CE')
            ->assertJsonPath('data.postal_code', '63500000')
            ->assertJsonPath('data.formatted_address', 'Rua de Exemplo, 10 - Bairro de Exemplo, Cidade de Exemplo - CE');

        Http::assertSent(fn ($request) => $request->hasHeader('User-Agent')
            && str_contains($request->header('User-Agent')[0], 'EcoMap')
            && ! str_contains($request->url(), 'googleapis'));
    }

    public function test_sem_chave_do_google_busca_e_detalha_pelo_openstreetmap(): void
    {
        config(['ecomap.google.server_key' => null]);
        Http::fake([
            'photon.komoot.io/*' => Http::response(['features' => [
                ['properties' => ['osm_type' => 'W', 'osm_id' => 123456, 'name' => 'Avenida de Exemplo',
                    'district' => 'Centro', 'city' => 'Cidade de Exemplo', 'state' => 'Ceará', 'countrycode' => 'BR']],
                ['properties' => ['osm_type' => 'N', 'osm_id' => 99, 'name' => 'Fora do Brasil', 'countrycode' => 'AR']],
            ]]),
            'nominatim.openstreetmap.org/lookup*' => Http::response([[
                'lat' => '-6.3601', 'lon' => '-39.3002',
                'address' => ['road' => 'Avenida de Exemplo', 'city' => 'Cidade de Exemplo', 'ISO3166-2-lvl4' => 'BR-CE'],
            ]]),
        ]);

        $user = User::factory()->create();
        $this->loginAs($user)->api('GET', 'places/autocomplete?q=Avenida de Exemplo&lat=-6.36&lng=-39.3')->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.place_id', 'osmplace_W123456')
            ->assertJsonPath('data.0.main_text', 'Avenida de Exemplo')
            ->assertJsonPath('data.0.secondary_text', 'Centro, Cidade de Exemplo, CE');

        $this->api('GET', 'places/osmplace_W123456')->assertOk()
            ->assertJsonPath('data.street', 'Avenida de Exemplo')
            ->assertJsonPath('data.state', 'CE')
            ->assertJsonPath('data.latitude', -6.3601)
            ->assertJsonPath('data.longitude', -39.3002);

        $this->api('GET', 'places/osmplace_X1234567')->assertNotFound();
    }
}
