<?php

namespace Tests\Feature;

use App\Models\CollectionPoint;
use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

class IguatuPointsMigrationTest extends TestCase
{
    private function runMigration(): void
    {
        $migration = require database_path('migrations/2026_12_17_000100_add_iguatu_collection_points.php');
        $migration->up();
    }

    public function test_sem_chave_do_google_entram_pendentes_com_pino_aproximado(): void
    {
        config(['ecomap.google.server_key' => null]);
        Http::fake();

        $this->runMigration();

        $points = CollectionPoint::query()->where('city', 'Iguatu')->get();
        $this->assertCount(6, $points);
        $this->assertTrue($points->every(fn ($p) => $p->status->value === 'pending'));
        $this->assertTrue($points->every(fn ($p) => $p->google_place_id === null));
        Http::assertNothingSent();

        $saco = $points->firstWhere('name', 'Saco Plast (Athos)');
        $this->assertSame('Em frente ao SB', $saco->complement);
        $this->assertSame(
            'Não recebe copos descartáveis nem embalagens de bolo',
            $saco->wasteCategories->firstWhere('slug', 'plastico-e-derivados')->pivot->conditions,
        );
        $this->assertEqualsCanonicalizing(['plastico-e-derivados', 'eletronicos-e-recarregaveis'], $saco->wasteCategories->pluck('slug')->all());
        $boti = $points->firstWhere('name', 'O Boticário Iguatu');
        $this->assertEqualsCanonicalizing(['plastico-e-derivados', 'vidro'], $boti->wasteCategories->pluck('slug')->all());
    }

    public function test_com_google_entram_ativos_no_pino_do_google_e_nao_duplicam(): void
    {
        config(['ecomap.google.server_key' => 'chave-de-teste', 'ecomap.geocoding.provider' => 'auto']);
        Http::fake(function (Request $request) {
            if (str_ends_with($request->url(), 'places:autocomplete')) {
                $id = 'place-'.md5($request['input']);
                // O endereço da Saco Plast não é achado: deve entrar pendente.
                if (str_contains($request['input'], 'Holanda Montenegro')) {
                    return Http::response(['suggestions' => []]);
                }

                return Http::response(['suggestions' => [['placePrediction' => [
                    'placeId' => $id, 'text' => ['text' => $request['input']],
                ]]]]);
            }
            $id = basename(parse_url($request->url(), PHP_URL_PATH));

            return Http::response([
                'id' => $id, 'formattedAddress' => 'Iguatu - CE',
                'location' => ['latitude' => -6.3611, 'longitude' => -39.2955],
                'addressComponents' => [],
            ]);
        });

        $this->runMigration();
        $this->runMigration();

        $points = CollectionPoint::query()->where('city', 'Iguatu')->get();
        $this->assertCount(6, $points);
        $this->assertSame(5, $points->where('status.value', 'active')->count());

        $tim = $points->firstWhere('name', 'TIM Iguatu');
        $this->assertSame('active', $tim->status->value);
        $this->assertEqualsWithDelta(-6.3611, (float) $tim->latitude, 0.00001);
        $this->assertNotNull($tim->google_place_id);

        $saco = $points->firstWhere('name', 'Saco Plast (Athos)');
        $this->assertSame('pending', $saco->status->value);
        $this->assertEqualsWithDelta(-6.3640580, (float) $saco->latitude, 0.00001);
    }

    public function test_resultado_fora_de_iguatu_vira_pino_aproximado(): void
    {
        config(['ecomap.google.server_key' => 'chave-de-teste', 'ecomap.geocoding.provider' => 'auto']);
        Http::fake([
            'places.googleapis.com/v1/places:autocomplete' => Http::response(['suggestions' => [['placePrediction' => [
                'placeId' => 'em-fortaleza', 'text' => ['text' => 'Fortaleza'],
            ]]]]),
            'places.googleapis.com/v1/places/*' => Http::response([
                'id' => 'em-fortaleza', 'formattedAddress' => 'Fortaleza - CE',
                'location' => ['latitude' => -3.73, 'longitude' => -38.52], 'addressComponents' => [],
            ]),
        ]);

        $this->runMigration();

        $points = CollectionPoint::query()->where('city', 'Iguatu')->get();
        $this->assertCount(6, $points);
        $this->assertTrue($points->every(fn ($p) => $p->status->value === 'pending' && (float) $p->latitude < -6));
    }
}
