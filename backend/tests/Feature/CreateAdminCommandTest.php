<?php

namespace Tests\Feature;

use App\Models\Role;
use App\Models\User;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;

class CreateAdminCommandTest extends TestCase
{
    public function test_cria_super_administrador_com_senha_gerada(): void
    {
        $role = $this->superRole();

        $this->artisan('ecomap:admin', ['email' => 'Novo.Admin@Example.com', '--name' => 'Ana', '--generate-password' => true])
            ->expectsOutputToContain('Super administrador criado: novo.admin@example.com')
            ->expectsOutputToContain('Senha provisória')
            ->assertSuccessful();

        $user = User::query()->where('email', 'novo.admin@example.com')->firstOrFail();
        $this->assertSame($role->id, $user->role_id);
        $this->assertSame('Ana', $user->name);
        $this->assertTrue($user->must_change_password);
        $this->assertNotNull($user->email_verified_at);
    }

    public function test_cria_com_senha_digitada(): void
    {
        $this->superRole();

        $this->artisan('ecomap:admin', ['email' => 'digitada@example.com'])
            ->expectsQuestion('Senha (12+ caracteres, com letras e números)', 'SenhaForte12345')
            ->expectsQuestion('Repita a senha', 'SenhaForte12345')
            ->assertSuccessful();

        $user = User::query()->where('email', 'digitada@example.com')->firstOrFail();
        $this->assertTrue(Hash::check('SenhaForte12345', $user->password));
        $this->assertFalse($user->must_change_password);
    }

    public function test_recusa_senha_fraca(): void
    {
        $this->superRole();

        $this->artisan('ecomap:admin', ['email' => 'fraca@example.com'])
            ->expectsQuestion('Senha (12+ caracteres, com letras e números)', 'curta1')
            ->assertFailed();

        $this->assertFalse(User::query()->where('email', 'fraca@example.com')->exists());
    }

    public function test_conta_existente_so_vira_admin_com_promote(): void
    {
        $role = $this->superRole();
        $user = User::factory()->create(['email' => 'cidada@example.com']);

        $this->artisan('ecomap:admin', ['email' => 'cidada@example.com', '--generate-password' => true])
            ->expectsOutputToContain('--promote')
            ->assertFailed();
        $this->assertNull($user->fresh()->role_id);

        $this->artisan('ecomap:admin', ['email' => 'cidada@example.com', '--promote' => true])
            ->assertSuccessful();
        $this->assertSame($role->id, $user->fresh()->role_id);
    }

    public function test_recusa_email_invalido_e_perfil_ausente(): void
    {
        $this->artisan('ecomap:admin', ['email' => 'nao-e-email', '--generate-password' => true])->assertFailed();

        Role::query()->where('name', Role::SUPER_ADMIN)->delete();
        $this->artisan('ecomap:admin', ['email' => 'ok@example.com', '--generate-password' => true])
            ->expectsOutputToContain('db:seed')
            ->assertFailed();
    }
}
