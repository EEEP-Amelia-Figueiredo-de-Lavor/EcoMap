<?php

use Database\Seeders\EducationalTextsSeeder;
use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;

return new class extends Migration
{
    /**
     * Leva a categoria de óleo de cozinha usado a instalações já existentes.
     * Numa instalação nova, quem faz isso é o EssentialSeeder. Categorias que
     * já existem não são alteradas.
     */
    public function up(): void
    {
        if (DB::table('waste_categories')->exists()) {
            (new EducationalTextsSeeder)->seedWasteCategories();
        }
    }

    /** Dados não são removidos ao reverter. */
    public function down(): void {}
};
