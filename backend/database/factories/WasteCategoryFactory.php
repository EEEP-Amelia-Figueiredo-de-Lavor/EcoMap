<?php

namespace Database\Factories;

use App\Models\WasteCategory;
use Illuminate\Database\Eloquent\Factories\Factory;
use Illuminate\Support\Str;

/** @extends Factory<WasteCategory> */
class WasteCategoryFactory extends Factory
{
    public function definition(): array
    {
        $name = 'Categoria '.fake()->unique()->word();

        return [
            'name' => $name,
            'slug' => Str::slug($name).'-'.fake()->unique()->numberBetween(1, 99999),
            'hazard_level' => 'none',
            'color_hex' => '#0596FF',
            'icon_key' => 'paper',
            'is_active' => true,
            'sort_order' => 50,
        ];
    }
}
