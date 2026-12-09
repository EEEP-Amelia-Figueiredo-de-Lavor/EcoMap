<?php

namespace Database\Seeders;

use App\Models\AppSetting;
use App\Services\SettingsService;
use Illuminate\Database\Seeder;

/**
 * Termos de uso e política de privacidade em vigor (versão 1.0).
 *
 * Só substitui o texto provisório (versões 0.x). Textos já publicados ou
 * editados pelo painel administrativo não são alterados.
 */
class LegalTextsSeeder extends Seeder
{
    public const VERSION = '1.0';

    private const FILES = [
        'legal.terms_of_use' => 'termos-de-uso.md',
        'legal.privacy_policy' => 'politica-de-privacidade.md',
    ];

    public function run(): void
    {
        foreach (self::FILES as $key => $file) {
            $body = trim((string) file_get_contents(database_path('legal/'.$file)));
            $setting = AppSetting::query()->find($key);

            if ($setting !== null && ! str_starts_with((string) ($setting->value['version'] ?? ''), '0.')) {
                continue;
            }

            AppSetting::query()->updateOrCreate(
                ['setting_key' => $key],
                ['value' => ['version' => self::VERSION, 'body' => $body], 'group' => 'legal'],
            );
        }

        app(SettingsService::class)->flush();
    }
}
