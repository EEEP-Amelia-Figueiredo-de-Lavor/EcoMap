<?php

namespace Database\Factories;

use App\Models\ContentCategory;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<ContentCategory> */
class ContentCategoryFactory extends Factory
{
    public function definition(): array
    {
        $n = fake()->unique()->numberBetween(1, 999999);

        return ['name' => "Categoria {$n}", 'slug' => "categoria-{$n}", 'is_active' => true, 'sort_order' => 1];
    }
}
