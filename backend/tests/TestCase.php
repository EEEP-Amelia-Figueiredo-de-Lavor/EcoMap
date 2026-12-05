<?php

namespace Tests;

use App\Models\Role;
use App\Models\User;
use App\Services\PasswordConfirmationService;
use Database\Seeders\EssentialSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Foundation\Testing\TestCase as BaseTestCase;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Mail;
use Illuminate\Testing\TestResponse;

abstract class TestCase extends BaseTestCase
{
    use RefreshDatabase;

    protected bool $seed = true;

    protected string $seeder = EssentialSeeder::class;

    private ?string $bearer = null;

    protected function setUp(): void
    {
        parent::setUp();

        // Nenhuma chamada externa nos testes: senhas vazadas (HIBP) e Google respondem simulados.
        Http::preventStrayRequests();
        Http::fake(['api.pwnedpasswords.com/*' => Http::response('', 200)]);
        Mail::fake();
        Cache::flush();
    }

    protected function superRole(): Role
    {
        return Role::query()->where('name', Role::SUPER_ADMIN)->firstOrFail();
    }

    /** Autentica com um token Sanctum real (um por aparelho). */
    protected function loginAs(User $user, string $device = 'Aparelho de teste'): static
    {
        $this->bearer = $user->createToken($device, ['*'], now()->addDay())->plainTextToken;

        return $this;
    }

    protected function admin(?Role $role = null, bool $twoFactor = true): User
    {
        return User::factory()->admin($role, $twoFactor)->create();
    }

    /** Simula a confirmação de senha recente no token atual. */
    protected function confirmPassword(User $user): static
    {
        $token = $user->tokens()->latest('id')->firstOrFail();
        Cache::put("password-confirmed:{$token->id}", now()->timestamp, now()->addMinutes(10));

        return $this;
    }

    protected function api(string $method, string $uri, array $data = []): TestResponse
    {
        // Cada requisição resolve o usuário de novo a partir do token (como no app).
        $this->app['auth']->forgetGuards();
        $headers = ['Accept' => 'application/json'];
        if ($this->bearer) {
            $headers['Authorization'] = 'Bearer '.$this->bearer;
        }

        return $this->json($method, '/api/v1/'.ltrim($uri, '/'), $data, $headers);
    }

    protected function logoutClient(): static
    {
        $this->bearer = null;

        return $this;
    }

    protected function useToken(?string $token): static
    {
        $this->bearer = $token;

        return $this;
    }

    protected function passwordConfirmation(): PasswordConfirmationService
    {
        return app(PasswordConfirmationService::class);
    }
}
