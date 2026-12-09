<?php

namespace Tests\Feature;

use App\Enums\LegalDocument;
use App\Models\AppSetting;
use App\Services\SettingsService;
use Database\Seeders\LegalTextsSeeder;
use Tests\TestCase;

class LegalTextsTest extends TestCase
{
    public function test_instalacao_nova_ja_vem_com_a_versao_1(): void
    {
        foreach (['legal.terms_of_use', 'legal.privacy_policy'] as $key) {
            $value = AppSetting::query()->findOrFail($key)->value;
            $this->assertSame('1.0', $value['version']);
            $this->assertStringNotContainsString('PROVISÓRIO', $value['body']);
            $this->assertStringNotContainsString('CPF', $value['body']);
        }
    }

    public function test_troca_o_provisorio_e_preserva_o_que_foi_editado(): void
    {
        AppSetting::query()->whereKey('legal.terms_of_use')->update(['value' => ['version' => '0.1', 'body' => 'provisório']]);
        AppSetting::query()->whereKey('legal.privacy_policy')->update(['value' => ['version' => '2.0', 'body' => 'Texto do administrador']]);

        (new LegalTextsSeeder)->run();

        $legal = app(SettingsService::class);
        $this->assertSame('1.0', $legal->legal(LegalDocument::TermsOfUse)['version']);
        $this->assertSame('2.0', $legal->legal(LegalDocument::PrivacyPolicy)['version']);
        $this->assertSame('Texto do administrador', $legal->legal(LegalDocument::PrivacyPolicy)['body']);
    }
}
