<?php

namespace Database\Seeders;

use Illuminate\Database\Seeder;

/**
 * `php artisan migrate:fresh --seed` recria o banco com os dados essenciais
 * e os conteúdos educativos.
 * Dados de exemplo (fictícios): `php artisan db:seed --class=DemoSeeder`.
 */
class DatabaseSeeder extends Seeder
{
    public function run(): void
    {
        $this->call(EssentialSeeder::class);
        $this->call(EducationalTextsSeeder::class);
    }
}
