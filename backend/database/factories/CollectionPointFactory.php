<?php

namespace Database\Factories;

use App\Enums\CollectionPointStatus;
use App\Models\CollectionPoint;
use App\Models\User;
use App\Models\WasteCategory;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<CollectionPoint> */
class CollectionPointFactory extends Factory
{
    public function definition(): array
    {
        return [
            'name' => '[EXEMPLO] Ponto '.fake()->unique()->numberBetween(1, 999999),
            'point_type' => 'ecoponto',
            'street' => 'Rua de Exemplo',
            'number' => '100',
            'city' => 'Cidade de Exemplo',
            'state' => 'EX',
            'latitude' => -6.3600000,
            'longitude' => -39.3000000,
        ];
    }

    public function configure(): static
    {
        return $this->afterMaking(fn (CollectionPoint $p) => $p->status ??= CollectionPointStatus::Active);
    }

    public function status(CollectionPointStatus $status): static
    {
        return $this->afterMaking(fn (CollectionPoint $p) => $p->status = $status);
    }

    public function pending(?User $by = null): static
    {
        return $this->afterMaking(function (CollectionPoint $p) use ($by) {
            $p->status = CollectionPointStatus::Pending;
            $p->submitted_by_user_id = ($by ?? User::factory()->create())->id;
        });
    }

    public function at(float $lat, float $lng): static
    {
        return $this->state(['latitude' => $lat, 'longitude' => $lng]);
    }

    public function accepting(WasteCategory ...$categories): static
    {
        return $this->afterCreating(function (CollectionPoint $p) use ($categories) {
            foreach ($categories as $c) {
                $p->wasteCategories()->attach($c->id, ['created_at' => now()]);
            }
        });
    }
}
