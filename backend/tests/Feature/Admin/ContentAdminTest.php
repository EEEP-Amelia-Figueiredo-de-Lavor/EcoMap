<?php

namespace Tests\Feature\Admin;

use App\Models\CollectionPoint;
use App\Models\ContentCategory;
use App\Models\EducationalContent;
use App\Models\WasteCategory;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class ContentAdminTest extends TestCase
{
    protected function setUp(): void
    {
        parent::setUp();
        $this->loginAs($this->admin());
    }

    public function test_conteudo_rascunho_publicar_exige_fonte_e_arquivar(): void
    {
        $cat = ContentCategory::factory()->create(['slug' => 'descarte']);

        $created = $this->api('POST', 'admin/educational-contents', [
            'content_category' => 'descarte',
            'title' => '[EXEMPLO] Como separar o lixo',
            'body' => "## Separação\n\nTexto de exemplo com [link seguro](https://example.com).",
        ])->assertCreated()->assertJsonPath('data.status.value', 'draft')->json('data');

        $this->api('POST', "admin/educational-contents/{$created['uuid']}/status", ['status' => 'published'])
            ->assertStatus(422)->assertJsonPath('code', 'source_required');

        $this->api('PATCH', "admin/educational-contents/{$created['uuid']}", ['source_reference' => '[EXEMPLO] Fonte fictícia'])->assertOk();
        $this->api('POST', "admin/educational-contents/{$created['uuid']}/status", ['status' => 'published'])
            ->assertOk()->assertJsonPath('data.status.value', 'published');

        $this->logoutClient()->api('GET', 'educational-contents/'.$created['slug'])->assertOk();
        $this->assertSame($cat->id, EducationalContent::query()->first()->content_category_id);
    }

    public function test_markdown_sem_html_e_links_somente_https(): void
    {
        ContentCategory::factory()->create(['slug' => 'descarte']);

        $this->api('POST', 'admin/educational-contents', [
            'content_category' => 'descarte', 'title' => '[EXEMPLO] Teste',
            'body' => 'Texto com [link inseguro](http://example.com) no meio.',
        ])->assertUnprocessable()->assertJsonValidationErrors('body');

        $this->api('POST', 'admin/educational-contents', [
            'content_category' => 'descarte', 'title' => '[EXEMPLO] Teste',
            'body' => 'Texto com <script>alert(1)</script> no meio do conteúdo.',
        ])->assertUnprocessable()->assertJsonValidationErrors('body');
    }

    public function test_capa_aceita_imagem_e_recusa_svg(): void
    {
        Storage::fake('local');
        ContentCategory::factory()->create(['slug' => 'descarte']);
        $uuid = $this->api('POST', 'admin/educational-contents', [
            'content_category' => 'descarte', 'title' => '[EXEMPLO] Capa', 'body' => 'Texto de exemplo com tamanho suficiente.',
        ])->json('data.uuid');

        $svg = UploadedFile::fake()->createWithContent('capa.png', '<svg xmlns="http://www.w3.org/2000/svg"></svg>');
        $this->api('POST', "admin/educational-contents/{$uuid}/cover", ['cover' => $svg])->assertUnprocessable();

        $png = UploadedFile::fake()->image('capa.png', 800, 400);
        $response = $this->api('POST', "admin/educational-contents/{$uuid}/cover", ['cover' => $png])->assertOk();
        $this->assertStringContainsString('signature=', $response->json('data.cover_url'));

        $key = EducationalContent::query()->first()->cover_storage_key;
        $this->assertStringEndsWith('.webp', $key);
        Storage::disk('local')->assertExists($key);

        $this->get($response->json('data.cover_url'))->assertOk();
        $this->get('/api/v1/media/covers/'.$uuid)->assertForbidden();
    }

    public function test_categorias_de_residuos_crud_e_protecao(): void
    {
        $created = $this->api('POST', 'admin/waste-categories', [
            'name' => 'Óleo de cozinha', 'hazard_level' => 'medium', 'color_hex' => '#aa7700', 'icon_key' => 'oil',
            'disposal_guidance' => 'Guarde em garrafa PET fechada.',
        ])->assertCreated()->assertJsonPath('data.slug', 'oleo-de-cozinha')->assertJsonPath('data.color_hex', '#AA7700')->json('data');

        $this->api('PATCH', "admin/waste-categories/{$created['uuid']}", ['is_active' => false])->assertOk();
        $this->logoutClient()->api('GET', 'waste-categories')->assertJsonCount(8, 'data');

        $this->loginAs($this->admin());
        $papel = WasteCategory::query()->where('slug', 'papel')->firstOrFail();
        CollectionPoint::factory()->accepting($papel)->create();
        $this->api('DELETE', "admin/waste-categories/{$papel->uuid}")->assertStatus(409)->assertJsonPath('code', 'category_in_use');
        $this->api('DELETE', "admin/waste-categories/{$created['uuid']}")->assertOk();

        $order = WasteCategory::query()->ordered()->pluck('uuid')->reverse()->values()->all();
        $this->api('PUT', 'admin/waste-categories/order', ['order' => $order])->assertOk();
        $this->assertSame('medicamentos-vencidos', WasteCategory::query()->ordered()->first()->slug);
    }

    public function test_categorias_de_conteudo(): void
    {
        $created = $this->api('POST', 'admin/content-categories', ['name' => 'Saúde e meio ambiente'])
            ->assertCreated()->assertJsonPath('data.slug', 'saude-e-meio-ambiente')->json('data');
        $this->api('PATCH', 'admin/content-categories/'.$created['slug'], ['is_active' => false])->assertOk()->assertJsonPath('data.is_active', false);
        $this->api('DELETE', 'admin/content-categories/'.$created['slug'])->assertOk();
    }
}
