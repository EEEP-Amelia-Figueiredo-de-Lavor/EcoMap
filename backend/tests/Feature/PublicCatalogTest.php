<?php

namespace Tests\Feature;

use App\Enums\CollectionPointStatus;
use App\Models\CollectionPoint;
use App\Models\ContentCategory;
use App\Models\EducationalContent;
use App\Models\WasteCategory;
use Tests\TestCase;

class PublicCatalogTest extends TestCase
{
    private function category(string $slug): WasteCategory
    {
        return WasteCategory::query()->where('slug', $slug)->firstOrFail();
    }

    public function test_categorias_do_design_na_ordem(): void
    {
        $this->api('GET', 'waste-categories')->assertOk()
            ->assertJsonCount(9, 'data')
            ->assertJsonPath('data.0.slug', 'papel')
            ->assertJsonPath('data.0.color_hex', '#0596FF')
            ->assertJsonPath('data.6.icon_key', 'wood')
            ->assertJsonPath('data.7.icon_key', 'medicine')
            ->assertJsonPath('data.8.slug', 'oleo-de-cozinha')
            ->assertJsonPath('data.8.icon_key', 'oil')
            ->assertJsonMissingPath('data.0.id');
    }

    public function test_busca_por_area_visivel_categoria_e_somente_ativos(): void
    {
        $papel = $this->category('papel');
        $vidro = $this->category('vidro');

        $near = CollectionPoint::factory()->at(-6.3600, -39.3000)->accepting($papel)->create();
        $far = CollectionPoint::factory()->at(-6.3700, -39.3100)->accepting($papel)->create();
        CollectionPoint::factory()->at(-6.3610, -39.3010)->accepting($vidro)->create();
        CollectionPoint::factory()->at(-6.3620, -39.3020)->status(CollectionPointStatus::Inactive)->accepting($papel)->create();
        CollectionPoint::factory()->at(-6.3630, -39.3030)->pending()->accepting($papel)->create();
        CollectionPoint::factory()->at(-3.7000, -38.5000)->accepting($papel)->create();

        $response = $this->api('GET', 'collection-points?category=papel&bbox=-6.40,-39.35,-6.30,-39.25')->assertOk();
        $this->assertSame([$near->uuid, $far->uuid], array_column($response->json('data'), 'uuid'));
        $response->assertJsonPath('data.0.categories.0.color_hex', '#0596FF');

        $byRadius = $this->api('GET', 'collection-points?category='.$papel->uuid.'&lat=-6.36&lng=-39.30&radius=500')->assertOk();
        $this->assertSame([$near->uuid], array_column($byRadius->json('data'), 'uuid'));
        $this->assertSame(0, $byRadius->json('data.0.distance_m'));
    }

    public function test_busca_exige_area_e_limita_tamanho(): void
    {
        $this->api('GET', 'collection-points?category=papel')->assertUnprocessable();
        $this->api('GET', 'collection-points?bbox=-30,-60,-1,-30')->assertUnprocessable()->assertJsonPath('errors.bbox.0', 'Aproxime o mapa para ver os pontos.');
    }

    public function test_detalhes_com_horarios_e_situacao(): void
    {
        $point = CollectionPoint::factory()->accepting($this->category('metal'))->create(['website' => 'https://example.com', 'phone' => '8835000000']);
        $this->api('GET', 'collection-points/'.$point->uuid)->assertOk()
            ->assertJsonPath('data.opening_status.label', 'Horário não informado')
            ->assertJsonPath('data.website', 'https://example.com');

        foreach (range(0, 6) as $d) {
            $point->schedules()->create(['weekday' => $d, 'opens_at' => '00:00', 'closes_at' => '23:59']);
        }
        $this->api('GET', 'collection-points/'.$point->uuid)->assertOk()->assertJsonPath('data.opening_status.state', 'open');

        $pending = CollectionPoint::factory()->pending()->create();
        $this->api('GET', 'collection-points/'.$pending->uuid)->assertNotFound();
    }

    public function test_conteudos_publicados_busca_e_leitura(): void
    {
        $cat = ContentCategory::factory()->create(['slug' => 'descarte']);
        $published = EducationalContent::factory()->published()->create([
            'content_category_id' => $cat->id, 'title' => '[EXEMPLO] Pilhas e baterias', 'body' => 'Pilhas contêm metais pesados como cádmio e chumbo.',
        ]);
        EducationalContent::factory()->create(['content_category_id' => $cat->id, 'title' => '[EXEMPLO] Rascunho sobre pilhas']);

        $this->api('GET', 'educational-contents')->assertOk()->assertJsonCount(1, 'data')->assertJsonMissingPath('data.0.body');
        $this->api('GET', 'educational-contents?search=pilhas')->assertOk()->assertJsonCount(1, 'data');
        $this->api('GET', 'educational-contents?search=inexistente')->assertOk()->assertJsonCount(0, 'data');
        $this->api('GET', 'educational-contents?category=descarte')->assertOk()->assertJsonCount(1, 'data');
        $this->api('GET', 'educational-contents/'.$published->slug)->assertOk()
            ->assertJsonPath('data.body', 'Pilhas contêm metais pesados como cádmio e chumbo.')
            ->assertJsonPath('data.source_reference', '[EXEMPLO] Fonte fictícia');
        $this->api('GET', 'content-categories')->assertOk()->assertJsonPath('data.0.slug', 'descarte');
    }

    public function test_pagina_do_mapa_do_windows_tem_csp_e_nao_expoe_dados(): void
    {
        $response = $this->get('/map-embed')->assertOk();
        $csp = $response->headers->get('Content-Security-Policy');
        $this->assertStringContainsString("default-src 'none'", $csp);
        $this->assertStringContainsString('https://maps.googleapis.com', $csp);
        $this->assertStringContainsString("frame-ancestors 'none'", $csp);
        $this->assertSame(404, $this->get('/')->status());
    }

    public function test_api_nao_habilita_cors(): void
    {
        $this->withHeaders(['Origin' => 'https://evil.example.com'])->getJson('/api/v1/waste-categories')
            ->assertOk()->assertHeaderMissing('Access-Control-Allow-Origin');
    }
}
