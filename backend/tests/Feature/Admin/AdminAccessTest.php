<?php

namespace Tests\Feature\Admin;

use App\Models\Role;
use App\Models\User;
use App\Support\PermissionCatalog;
use Tests\TestCase;

class AdminAccessTest extends TestCase
{
    public function test_cidadao_recebe_403_na_area_administrativa(): void
    {
        $this->loginAs(User::factory()->create())->api('GET', 'admin/dashboard')->assertForbidden();
    }

    public function test_administrador_sem_2fa_so_acessa_a_configuracao_do_2fa(): void
    {
        $admin = $this->admin(twoFactor: false);
        $this->loginAs($admin);

        $this->api('GET', 'admin/dashboard')->assertForbidden()->assertJsonPath('code', 'two_factor_setup_required');
        $this->api('POST', 'me/two-factor')->assertOk();
    }

    public function test_administrador_com_troca_de_senha_pendente(): void
    {
        $admin = $this->admin();
        $admin->forceFill(['must_change_password' => true])->save();
        $this->loginAs($admin)->api('GET', 'admin/dashboard')->assertForbidden()->assertJsonPath('code', 'password_change_required');

        // A nova senha de administrador precisa de 12 caracteres.
        $this->api('PUT', 'me/password', ['current_password' => 'senhaDeAdmin12345', 'password' => 'curta1234', 'password_confirmation' => 'curta1234'])
            ->assertUnprocessable()->assertJsonValidationErrors('password');
        $this->api('PUT', 'me/password', ['current_password' => 'senhaDeAdmin12345', 'password' => 'novaSenhaAdmin789', 'password_confirmation' => 'novaSenhaAdmin789'])->assertOk();
        $this->api('GET', 'admin/dashboard')->assertOk();
    }

    public function test_sessao_de_administrador_expira_apos_30_minutos_sem_uso(): void
    {
        $admin = $this->admin();
        $this->loginAs($admin)->api('GET', 'admin/dashboard')->assertOk();

        $this->travel(20)->minutes();
        $this->api('GET', 'admin/dashboard')->assertOk();

        $this->travel(31)->minutes();
        $this->api('GET', 'admin/dashboard')->assertUnauthorized();
        $this->assertSame(0, $admin->tokens()->count());
    }

    public function test_sessao_de_administrador_expira_em_8_horas(): void
    {
        $admin = $this->admin();
        $token = $admin->createToken('PC', ['*'], now()->addHours(8))->plainTextToken;
        $this->useToken($token);

        for ($i = 0; $i < 17; $i++) {
            $this->travel(29)->minutes();
            $this->api('GET', 'admin/dashboard');
        }
        $this->api('GET', 'admin/dashboard')->assertUnauthorized();
    }

    public function test_permissoes_por_perfil(): void
    {
        $role = Role::factory()->withPermissions(PermissionCatalog::moderator())->create();
        $moderator = $this->admin($role);
        $this->loginAs($moderator);

        $this->api('GET', 'admin/dashboard')->assertOk();
        $this->api('GET', 'admin/collection-points?status=pending')->assertOk();
        $this->api('GET', 'admin/statistics')->assertOk();

        $this->api('GET', 'admin/users')->assertForbidden()->assertJsonPath('message', 'Você não tem permissão para esta ação.');
        $this->api('GET', 'admin/settings')->assertForbidden();
        $this->api('POST', 'admin/collection-points', [])->assertForbidden();
        $this->api('GET', 'admin/activity-logs')->assertForbidden();
        $this->api('GET', 'me')->assertJsonPath('data.role.permissions', PermissionCatalog::moderator());
    }

    public function test_respostas_administrativas_nao_ficam_em_cache(): void
    {
        $this->loginAs($this->admin())->api('GET', 'admin/dashboard')->assertOk()
            ->assertHeader('Cache-Control', 'no-store, private');
    }
}
