<?php

namespace Database\Factories;

use App\Enums\UserStatus;
use App\Models\Role;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;
use PragmaRX\Google2FA\Google2FA;

/**
 * @extends Factory<User>
 */
class UserFactory extends Factory
{
    public const PASSWORD = 'senhaDeTeste123';

    public function definition(): array
    {
        return [
            'name' => fake()->name(),
            'email' => fake()->unique()->userName().'@example.com',
            'password' => self::PASSWORD,
        ];
    }

    public function configure(): static
    {
        return $this->afterMaking(function (User $user) {
            $user->email_verified_at ??= now();
        });
    }

    public function unverified(): static
    {
        return $this->afterMaking(fn (User $user) => $user->email_verified_at = null)
            ->afterCreating(fn (User $user) => $user->forceFill(['email_verified_at' => null])->save());
    }

    public function suspended(): static
    {
        return $this->afterMaking(fn (User $user) => $user->status = UserStatus::Suspended);
    }

    /** Administrador pronto para a área administrativa (senha forte e 2FA confirmado). */
    public function admin(?Role $role = null, bool $twoFactor = true): static
    {
        return $this->state(['password' => 'senhaDeAdmin12345'])->afterMaking(function (User $user) use ($role, $twoFactor) {
            $user->role_id = ($role ?? Role::query()->where('name', Role::SUPER_ADMIN)->firstOrFail())->id;
            if ($twoFactor) {
                $user->two_factor_secret = app(Google2FA::class)->generateSecretKey(32);
                $user->two_factor_confirmed_at = now();
                $user->two_factor_recovery_codes = [];
            }
        });
    }
}
