<?php

use Database\Seeders\LegalTextsSeeder;
use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;

return new class extends Migration
{
    /**
     * Troca o texto provisório dos termos e da política pela versão 1.0 em
     * instalações já existentes. Numa instalação nova, quem faz isso é o
     * EssentialSeeder.
     */
    public function up(): void
    {
        if (DB::table('app_settings')->where('setting_key', 'like', 'legal.%')->exists()) {
            (new LegalTextsSeeder)->run();
        }
    }

    /** Dados não são removidos ao reverter. */
    public function down(): void {}
};
