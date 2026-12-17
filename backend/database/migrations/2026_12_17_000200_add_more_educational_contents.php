<?php

use Database\Seeders\EducationalTextsSeeder;
use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;

return new class extends Migration
{
    /**
     * Leva os novos conteúdos da aba Aprenda (mitos e verdades, óleo, plástico,
     * vidro e papel, lâmpadas, caixinha e latinha, a lei do lixo) a instalações
     * já existentes. Conteúdos que já existem, inclusive os editados por um
     * administrador, não são alterados. Numa instalação nova, quem faz isso é
     * o DatabaseSeeder.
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
