<?php

namespace Tests\Feature;

use App\Enums\ContentStatus;
use App\Models\EducationalContent;
use App\Models\WasteCategory;
use App\Services\EducationalContentService;
use Database\Seeders\EducationalTextsSeeder;
use Tests\TestCase;

class EducationalTextsTest extends TestCase
{
    public function test_textos_completos_e_dentro_dos_limites(): void
    {
        (new EducationalTextsSeeder)->run();

        foreach (WasteCategory::query()->get() as $category) {
            $this->assertStringNotContainsString('provisório', (string) $category->disposal_guidance);
            $this->assertLessThanOrEqual(2000, mb_strlen((string) $category->description), $category->slug);
            $this->assertLessThanOrEqual(5000, mb_strlen((string) $category->disposal_guidance), $category->slug);
            $this->assertLessThanOrEqual(5000, mb_strlen((string) $category->health_risk_notes), $category->slug);
        }

        $contents = EducationalContent::query()->get();
        $this->assertCount(21, $contents);
        foreach ($contents as $content) {
            EducationalContentService::validateMarkdown($content->body);
            $this->assertLessThanOrEqual(500, mb_strlen((string) $content->summary));
            $this->assertLessThanOrEqual(500, mb_strlen((string) $content->source_reference));
        }
    }

    public function test_atualiza_o_provisorio_e_preserva_o_que_foi_editado(): void
    {
        WasteCategory::query()->where('slug', 'papel')->update(['disposal_guidance' => '[Texto provisório — revisar] antigo']);
        WasteCategory::query()->where('slug', 'metal')->update(['disposal_guidance' => 'Texto do administrador']);

        (new EducationalTextsSeeder)->run();

        $this->assertStringContainsString('O que entra', WasteCategory::query()->where('slug', 'papel')->value('disposal_guidance'));
        $this->assertSame('Texto do administrador', WasteCategory::query()->where('slug', 'metal')->value('disposal_guidance'));
        $this->assertSame(9, WasteCategory::query()->count());
        $this->assertSame(21, EducationalContent::query()->count());
    }

    public function test_migration_leva_os_novos_conteudos_sem_mexer_nos_editados(): void
    {
        (new EducationalTextsSeeder)->run();
        EducationalContent::query()->where('slug', 'mitos-e-verdades-da-reciclagem')->forceDelete();
        EducationalContent::query()->where('slug', 'como-separar-o-lixo-em-casa')->update(['title' => 'Título do administrador']);

        $migration = require database_path('migrations/2026_12_17_000200_add_more_educational_contents.php');
        $migration->up();
        $migration->up();

        $novo = EducationalContent::query()->where('slug', 'mitos-e-verdades-da-reciclagem')->firstOrFail();
        $this->assertSame(ContentStatus::Published, $novo->status);
        $this->assertSame('mitos-e-verdades', $novo->category->slug);
        $this->assertSame('Título do administrador', EducationalContent::query()->where('slug', 'como-separar-o-lixo-em-casa')->value('title'));
        $this->assertSame(21, EducationalContent::query()->count());
    }
}
