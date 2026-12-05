<?php

namespace Database\Factories;

use App\Models\Permission;
use App\Models\Role;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<Role> */
class RoleFactory extends Factory
{
    public function definition(): array
    {
        return ['name' => 'Perfil '.fake()->unique()->numberBetween(1, 999999), 'description' => null];
    }

    /** @param list<string> $slugs */
    public function withPermissions(array $slugs): static
    {
        return $this->afterCreating(fn (Role $r) => $r->permissions()->sync(Permission::query()->whereIn('slug', $slugs)->pluck('id')));
    }
}
