<?php

use Database\Seeders\EducationalTextsSeeder;
use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;

return new class extends Migration
{
    /**
     * Leva os textos revisados e a categoria de medicamentos a instalações já
     * existentes. Numa instalação nova, quem faz isso é o EssentialSeeder.
     */
    public function up(): void
    {
        if (DB::table('waste_categories')->exists()) {
            (new EducationalTextsSeeder)->run();
        }
    }

    /** Dados não são removidos ao reverter. */
    public function down(): void {}
};
