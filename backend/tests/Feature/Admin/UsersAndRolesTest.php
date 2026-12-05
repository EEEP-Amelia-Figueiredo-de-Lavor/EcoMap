<?php

namespace Tests\Feature\Admin;

use App\Mail\SecurityNoticeMail;
use App\Models\AdminActivityLog;
use App\Models\Role;
use App\Models\User;
use App\Support\Cpf;
use App\Support\PermissionCatalog;
use Illuminate\Support\Facades\Mail;
use Tests\TestCase;

class UsersAndRolesTest extends TestCase
{
    private User $admin;

    protected function setUp(): void
    {
        parent::setUp();
        $this->admin = $this->admin();
        $this->loginAs($this->admin);
    }

    public function test_lista_mascara_email_e_cpf_e_detalhe_registra_acesso(): void
    {
        $citizen = User::factory()->create(['name' => 'Aaa Cidadã', 'email' => 'fulana@gmail.com']);
        $citizen->forceFill(['cpf_encrypted' => '52998224725', 'cpf_hash' => Cpf::hash('52998224725')])->save();

        $list = $this->api('GET', 'admin/users?search=fulana')->assertOk();
        $list->assertJsonPath('data.0.email', 'fu***@gmail.com')->assertJsonPath('data.0.cpf_masked', '***.982.247-**');
        $this->api('GET', 'admin/users?search=529.982.247-25')->assertOk()->assertJsonCount(1, 'data');

        $this->api('GET', "admin/users/{$citizen->uuid}")->assertOk()
            ->assertJsonPath('data.email', 'fulana@gmail.com')
            ->assertJsonPath('data.cpf_masked', '***.982.247-**');
        $this->assertTrue(AdminActivityLog::query()->where('action', 'user.viewed')->exists());
    }

    public function test_suspender_exige_senha_confirmada_e_revoga_tokens(): void
    {
        $citizen = User::factory()->create();
        $citizen->createToken('celular');

        $this->api('POST', "admin/users/{$citizen->uuid}/suspend", ['reason' => 'Sugestões falsas repetidas.'])
            ->assertStatus(423)->assertJsonPath('code', 'password_confirmation_required');

        $this->api('POST', 'me/confirm-password', ['password' => 'senhaErrada123'])->assertStatus(422);
        $this->api('POST', 'me/confirm-password', ['password' => 'senhaDeAdmin12345'])->assertOk();
        $this->api('POST', "admin/users/{$citizen->uuid}/suspend", ['reason' => 'Sugestões falsas repetidas.'])->assertOk();

        $this->assertSame('suspended', $citizen->fresh()->status->value);
        $this->assertSame(0, $citizen->tokens()->count());
        $log = AdminActivityLog::query()->where('action', 'user.suspended')->firstOrFail();
        $this->assertSame('Sugestões falsas repetidas.', $log->changes['reason']);

        $this->api('POST', "admin/users/{$citizen->uuid}/reactivate", ['reason' => 'Revisado com o cidadão.'])->assertOk();
        $this->assertSame('active', $citizen->fresh()->status->value);
    }

    public function test_confirmacao_de_senha_vale_10_minutos(): void
    {
        $citizen = User::factory()->create();
        $this->api('POST', 'me/confirm-password', ['password' => 'senhaDeAdmin12345'])->assertOk();
        $this->travel(11)->minutes();
        // Mantém a sessão ativa (30 min sem uso) e confere a expiração da confirmação.
        $this->api('POST', "admin/users/{$citizen->uuid}/suspend", ['reason' => 'Motivo de teste.'])->assertStatus(423);
    }

    public function test_dar_perfil_exige_usuario_ativo_verificado_e_prepara_primeiro_acesso(): void
    {
        $moderatorRole = Role::factory()->withPermissions(PermissionCatalog::moderator())->create(['name' => 'Moderador']);
        $unverified = User::factory()->unverified()->create();
        $target = User::factory()->create();
        $target->createToken('celular');
        $this->confirmPassword($this->admin);

        $this->api('PUT', "admin/users/{$unverified->uuid}/role", ['role_id' => $moderatorRole->id])
            ->assertStatus(422)->assertJsonPath('code', 'user_not_eligible');

        $this->api('PUT', "admin/users/{$target->uuid}/role", ['role_id' => $moderatorRole->id])->assertOk();

        $fresh = $target->fresh();
        $this->assertSame($moderatorRole->id, $fresh->role_id);
        $this->assertTrue($fresh->must_change_password);
        $this->assertSame(0, $fresh->tokens()->count());
        Mail::assertQueued(SecurityNoticeMail::class);

        $this->api('DELETE', "admin/users/{$target->uuid}/role")->assertOk();
        $this->assertNull($target->fresh()->role_id);
    }

    public function test_ninguem_altera_o_proprio_perfil_e_ultimo_super_admin_protegido(): void
    {
        $this->confirmPassword($this->admin);
        $this->api('DELETE', "admin/users/{$this->admin->uuid}/role")->assertForbidden();
        $this->api('POST', "admin/users/{$this->admin->uuid}/suspend", ['reason' => 'Teste de proteção.'])->assertForbidden();

        $other = $this->admin(Role::factory()->withPermissions(['admins.manage', 'users.manage'])->create());
        $this->loginAs($other)->confirmPassword($other);
        $this->api('DELETE', "admin/users/{$this->admin->uuid}/role")
            ->assertStatus(409)->assertJsonPath('message', 'O último super administrador não pode perder o perfil.');
        $this->api('POST', "admin/users/{$this->admin->uuid}/suspend", ['reason' => 'Teste de proteção.'])
            ->assertStatus(409)->assertJsonPath('message', 'O último super administrador não pode ser suspenso.');
    }

    public function test_perfis_do_sistema_protegidos_e_permissoes(): void
    {
        $this->confirmPassword($this->admin);
        $super = $this->superRole();

        $this->api('PUT', "admin/roles/{$super->id}", ['permissions' => ['statistics.view']])->assertForbidden();

        $created = $this->api('POST', 'admin/roles', ['name' => 'Editor de conteúdo', 'permissions' => ['contents.manage', 'content_categories.manage']])
            ->assertCreated()->json('data');
        $this->api('PATCH', "admin/roles/{$created['id']}", ['permissions' => ['contents.manage']])->assertOk()
            ->assertJsonPath('data.permissions', ['contents.manage']);
        $this->api('POST', 'admin/roles', ['name' => 'Inválido', 'permissions' => ['nao.existe']])->assertUnprocessable();
        $this->api('DELETE', "admin/roles/{$super->id}")->assertStatus(409);
        $this->api('DELETE', "admin/roles/{$created['id']}")->assertOk();
        $this->api('GET', 'admin/permissions')->assertOk()->assertJsonCount(count(PermissionCatalog::slugs()), 'data');
    }

    public function test_desconectar_aparelhos_de_um_administrador(): void
    {
        $other = $this->admin(Role::factory()->withPermissions(['statistics.view'])->create());
        $other->createToken('PC');
        $this->confirmPassword($this->admin);

        $this->api('DELETE', "admin/users/{$other->uuid}/devices")->assertOk()->assertJsonPath('disconnected', 1);
        $this->assertSame(0, $other->tokens()->count());
    }

    public function test_historico_e_configuracoes(): void
    {
        $this->api('GET', 'admin/settings')->assertOk()->assertJsonFragment(['key' => 'points.max_suggestions_per_day', 'value' => 5]);

        $this->api('PUT', 'admin/settings', ['settings' => ['points.max_suggestions_per_day' => 3]])->assertStatus(423);
        $this->confirmPassword($this->admin);
        $this->api('PUT', 'admin/settings', ['settings' => ['points.max_suggestions_per_day' => 0]])->assertUnprocessable();
        $this->api('PUT', 'admin/settings', ['settings' => [
            'points.max_suggestions_per_day' => 3,
            'legal.terms_of_use' => ['version' => '1.0', 'body' => 'Novo texto dos termos.'],
        ]])->assertOk()->assertJsonPath('message', 'Configurações salvas.');

        $this->api('GET', 'legal/terms-of-use')->assertJsonPath('data.version', '1.0');
        $logs = $this->api('GET', 'admin/activity-logs?action=settings')->assertOk();
        $this->assertSame(3, $logs->json('data.0.changes')['points.max_suggestions_per_day']['new']);
        $this->assertNotNull($logs->json('data.0.actor.email_masked'));
    }
}
