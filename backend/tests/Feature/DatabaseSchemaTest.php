<?php

namespace Tests\Feature;

use App\Models\CollectionPoint;
use App\Models\WasteCategory;
use App\Services\GeoQuery;
use Illuminate\Database\QueryException;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Tests\TestCase;

class DatabaseSchemaTest extends TestCase
{
    public function test_todas_as_tabelas_e_colunas_tem_comentario(): void
    {
        $db = DB::getDatabaseName();
        $tables = DB::select("SELECT table_name AS t FROM information_schema.tables WHERE table_schema = ? AND table_comment = '' AND table_name <> 'migrations'", [$db]);
        $columns = DB::select("SELECT table_name AS t, column_name AS c FROM information_schema.columns WHERE table_schema = ? AND column_comment = '' AND table_name <> 'migrations'", [$db]);

        $this->assertSame([], $tables);
        $this->assertSame([], $columns);
    }

    public function test_consulta_por_area_e_distancia(): void
    {
        $perto = CollectionPoint::factory()->at(-6.3598, -39.2986)->create();
        CollectionPoint::factory()->at(-6.5000, -39.2986)->create();

        $query = CollectionPoint::query()->select('collection_points.*');
        GeoQuery::withinRadius($query, -6.3698, -39.2986, 2000);
        GeoQuery::selectDistance($query, -6.3698, -39.2986);
        $found = $query->get();

        // 0,01 grau de latitude são cerca de 1.112 m.
        $this->assertSame([$perto->id], $found->pluck('id')->all());
        $this->assertEqualsWithDelta(1112, $found->first()->distance_m, 2);
    }

    public function test_indice_de_latitude_e_longitude(): void
    {
        $columns = collect(Schema::getIndexes('collection_points'))->pluck('columns')->all();

        $this->assertContains(['latitude', 'longitude'], $columns);
    }

    public function test_check_constraints(): void
    {
        $this->expectException(QueryException::class);
        CollectionPoint::factory()->at(95, 0)->create();
    }

    public function test_relacionamentos(): void
    {
        $category = WasteCategory::query()->where('slug', 'papel')->firstOrFail();
        $point = CollectionPoint::factory()->accepting($category)->create();
        $point->schedules()->create(['weekday' => 1, 'opens_at' => '08:00', 'closes_at' => '12:00']);

        $this->assertTrue($point->fresh()->wasteCategories->first()->is($category));
        $this->assertCount(1, $point->fresh()->schedules);
        $this->assertSame(8, WasteCategory::query()->count());
    }
}
