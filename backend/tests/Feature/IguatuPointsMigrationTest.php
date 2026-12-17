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

    /** Posição esperada (approx) de cada busca, igual à da migration. */
    private const APPROX = [
        'TIM, Rua Floriano Peixoto, 651, Iguatu - CE' => [-6.3603076, -39.2976517],
        'Magazine Luiza, Rua Gustavo Correia, 28, Iguatu - CE' => [-6.3629676, -39.2986318],
        'O Boticário, Rua Epitácio Pessoa, 122, Iguatu - CE' => [-6.3621064, -39.2979684],
        'Sucata o Tom, Avenida Presidente Eurico Dutra, 218, Iguatu - CE' => [-6.3835946, -39.3088852],
        'Sucatão, Rua K, 171, Areias II, Iguatu - CE' => [-6.3517061, -39.3069221],
        'Avenida Doutor José Holanda Montenegro, 2379, Iguatu - CE' => [-6.3640580, -39.2977320],
    ];

    /** Google simulado: devolve cada busca deslocada $offsetLat graus da posição esperada. */
    private function fakeGoogle(float $offsetLat, array $notFound = []): void
    {
        config(['ecomap.google.server_key' => 'chave-de-teste', 'ecomap.geocoding.provider' => 'auto']);
        $ids = [];
        Http::fake(function (Request $request) use ($offsetLat, $notFound, &$ids) {
            if (str_ends_with($request->url(), 'places:autocomplete')) {
                $input = $request['input'];
                foreach ($notFound as $needle) {
                    if (str_contains($input, $needle)) {
                        return Http::response(['suggestions' => []]);
                    }
                }
                $id = 'place-'.md5($input);
                $ids[$id] = self::APPROX[$input];

                return Http::response(['suggestions' => [['placePrediction' => ['placeId' => $id, 'text' => ['text' => $input]]]]]);
            }
            $id = basename(parse_url($request->url(), PHP_URL_PATH));
            [$lat, $lng] = $ids[$id];

            return Http::response([
                'id' => $id, 'formattedAddress' => 'Iguatu - CE',
                'location' => ['latitude' => $lat + $offsetLat, 'longitude' => $lng],
                'addressComponents' => [],
            ]);
        });
    }

    public function test_google_perto_do_esperado_entra_ativo_e_nao_duplica(): void
    {
        // ~110 m ao norte da posição esperada; a Saco Plast não é achada.
        $this->fakeGoogle(0.001, ['Holanda Montenegro']);

        $this->runMigration();
        $this->runMigration();

        $points = CollectionPoint::query()->where('city', 'Iguatu')->get();
        $this->assertCount(6, $points);
        $this->assertSame(5, $points->where('status.value', 'active')->count());

        $tim = $points->firstWhere('name', 'TIM Iguatu');
        $this->assertEqualsWithDelta(-6.3593076, (float) $tim->latitude, 0.00001);
        $this->assertNotNull($tim->google_place_id);

        $saco = $points->firstWhere('name', 'Saco Plast (Athos)');
        $this->assertSame('pending', $saco->status->value);
        $this->assertEqualsWithDelta(-6.3640580, (float) $saco->latitude, 0.00001);
        $this->assertNull($saco->neighborhood);
    }

    public function test_google_dentro_de_iguatu_mas_longe_do_esperado_fica_pendente(): void
    {
        // ~2,2 km do esperado: ainda em Iguatu, mas provavelmente outro lugar.
        $this->fakeGoogle(0.02);

        $this->runMigration();

        $points = CollectionPoint::query()->where('city', 'Iguatu')->get();
        $this->assertCount(6, $points);
        $this->assertTrue($points->every(fn ($p) => $p->status->value === 'pending' && $p->google_place_id === null));
        $tim = $points->firstWhere('name', 'TIM Iguatu');
        $this->assertEqualsWithDelta(-6.3603076, (float) $tim->latitude, 0.00001);
    }

    public function test_resultado_em_outra_cidade_vira_pino_aproximado(): void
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
