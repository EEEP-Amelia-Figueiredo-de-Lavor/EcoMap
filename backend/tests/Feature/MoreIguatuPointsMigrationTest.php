<?php

namespace Tests\Feature;

use App\Models\CollectionPoint;
use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

class MoreIguatuPointsMigrationTest extends TestCase
{
    private function runFile(string $file): void
    {
        $migration = require database_path("migrations/{$file}.php");
        $migration->up();
    }

    private function runBoth(): void
    {
        $this->runFile('2026_12_17_000100_add_iguatu_collection_points');
        $this->runFile('2026_12_18_000100_add_more_iguatu_collection_points');
    }

    public function test_sem_google_cadastra_os_novos_pendentes_e_corrige_os_antigos(): void
    {
        config(['ecomap.google.server_key' => null]);
        Http::fake();

        $this->runBoth();

        $points = CollectionPoint::query()->where('city', 'Iguatu')->get();
        $this->assertCount(12, $points);
        $this->assertTrue($points->every(fn ($p) => $p->status->value === 'pending'));

        $this->assertSame('(88) 99999-3237', $points->firstWhere('name', 'Sucata o Tom')->phone);

        $this->assertNull($points->firstWhere('name', 'Sucatão'));
        $sucatao = $points->firstWhere('name', 'Sucatão Aços Metálicos');
        $this->assertSame('BR-122', $sucatao->street);
        $this->assertSame('(85) 98815-7747', $sucatao->phone);
        $this->assertSame(['metal'], $sucatao->wasteCategories->pluck('slug')->all());

        $nicael = $points->firstWhere('name', 'Sucata do Nicael');
        $sabado = DB::table('collection_point_schedules')->where('collection_point_id', $nicael->id)->where('weekday', 6)->get();
        $this->assertCount(1, $sabado);
        $this->assertSame(11, DB::table('collection_point_schedules')->where('collection_point_id', $nicael->id)->count());

        $nogueira = $points->firstWhere('name', 'R S Nogueira Reciclagem');
        $this->assertEqualsCanonicalizing(['plastico-e-derivados', 'metal', 'papel'], $nogueira->wasteCategories->pluck('slug')->all());
    }

    public function test_pontos_a_confirmar_ficam_pendentes_mesmo_com_google_e_nao_duplica(): void
    {
        config(['ecomap.google.server_key' => 'chave-de-teste', 'ecomap.geocoding.provider' => 'auto']);
        $seen = [];
        Http::fake(function (Request $request) use (&$seen) {
            if (str_ends_with($request->url(), 'places:autocomplete')) {
                $id = 'place-'.md5($request['input']);
                $seen[$id] = true;

                return Http::response(['suggestions' => [['placePrediction' => ['placeId' => $id, 'text' => ['text' => $request['input']]]]]]);
            }

            return Http::response(['id' => basename(parse_url($request->url(), PHP_URL_PATH)), 'formattedAddress' => 'Iguatu - CE',
                'location' => ['latitude' => -6.3625, 'longitude' => -39.2980], 'addressComponents' => []]);
        });

        // A migration nova roda sozinha (antigos já existentes não são exigidos)
        // e pode rodar duas vezes sem duplicar.
        $this->runFile('2026_12_18_000100_add_more_iguatu_collection_points');
        $this->runFile('2026_12_18_000100_add_more_iguatu_collection_points');

        $points = CollectionPoint::query()->where('city', 'Iguatu')->get();
        $this->assertCount(6, $points);
        // Os pontos a confirmar ficam pendentes mesmo com o Google achando o lugar.
        foreach (['Recicle Pimentel', 'ASCMARI – Associação de Catadores de Iguatu', 'CORRAJ – Consórcio de Resíduos do Alto Jaguaribe'] as $name) {
            $this->assertSame('pending', $points->firstWhere('name', $name)->status->value, $name);
        }
    }

    public function test_preserva_sucatao_editado_por_administrador(): void
    {
        config(['ecomap.google.server_key' => null]);
        Http::fake();
        $this->runFile('2026_12_17_000100_add_iguatu_collection_points');
        DB::table('collection_points')->where('name', 'Sucatão')->update(['street' => 'Rua ajustada pelo admin']);
        DB::table('collection_points')->where('name', 'Sucata o Tom')->update(['phone' => '(88) 0000-0000']);

        $this->runFile('2026_12_18_000100_add_more_iguatu_collection_points');

        $this->assertSame('Rua ajustada pelo admin', CollectionPoint::query()->where('name', 'Sucatão')->value('street'));
        $this->assertSame('(88) 0000-0000', CollectionPoint::query()->where('name', 'Sucata o Tom')->value('phone'));
    }
}
