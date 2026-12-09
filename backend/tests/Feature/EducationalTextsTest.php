<?php

namespace Tests\Feature;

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
        $this->assertCount(6, $contents);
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
        $this->assertSame(6, EducationalContent::query()->count());
    }
}
