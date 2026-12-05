<?php

namespace Tests\Feature;

use App\Models\CollectionPoint;
use App\Models\WasteCategory;
use Illuminate\Database\QueryException;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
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

    public function test_coluna_espacial_gerada_e_indice_usado(): void
    {
        $point = CollectionPoint::factory()->at(-6.36, -39.30)->create();
        $row = DB::selectOne('SELECT ST_Latitude(location) AS lat, ST_Longitude(location) AS lng, ST_SRID(location) AS srid FROM collection_points WHERE id = ?', [$point->id]);

        $this->assertEqualsWithDelta(-6.36, $row->lat, 0.0000001);
        $this->assertEqualsWithDelta(-39.30, $row->lng, 0.0000001);
        $this->assertSame(4326, (int) $row->srid);

        // Com volume, a consulta por área usa o índice espacial.
        $rows = [];
        for ($i = 0; $i < 400; $i++) {
            $rows[] = ['uuid' => (string) Str::uuid(), 'name' => "[EXEMPLO] {$i}", 'point_type' => 'other', 'status' => 'active',
                'street' => 'Rua', 'city' => 'Cidade', 'state' => 'EX', 'latitude' => -30 + $i * 0.1, 'longitude' => -60 + $i * 0.05];
        }
        DB::table('collection_points')->insert($rows);
        DB::statement('ANALYZE TABLE collection_points');

        $plan = DB::select("EXPLAIN SELECT id FROM collection_points WHERE MBRContains(ST_GeomFromText('POLYGON((-40 -7, -39 -7, -39 -6, -40 -6, -40 -7))', 4326, 'axis-order=long-lat'), location)");
        $this->assertStringContainsString('collection_points_location_spatial', (string) $plan[0]->possible_keys);
        $this->assertSame('collection_points_location_spatial', $plan[0]->key);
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
        $this->assertSame(7, WasteCategory::query()->count());
    }
}
