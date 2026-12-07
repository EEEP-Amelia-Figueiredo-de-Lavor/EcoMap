<?php

namespace Tests\Feature;

use App\Enums\CollectionPointStatus;
use App\Mail\SecurityNoticeMail;
use App\Models\CollectionPoint;
use App\Models\User;
use App\Models\WasteCategory;
use App\Services\Auth\TwoFactorService;
use App\Support\Cpf;
use Database\Factories\UserFactory;
use Illuminate\Support\Facades\Mail;
use PragmaRX\Google2FA\Google2FA;
use Tests\TestCase;

class AccountTest extends TestCase
{
    public function test_perfil_mostra_cpf_mascarado_e_nunca_o_id(): void
    {
        $user = User::factory()->create();
        $user->forceFill(['cpf_encrypted' => '52998224725', 'cpf_hash' => Cpf::hash('52998224725')])->save();

        $this->loginAs($user)->api('GET', 'me')->assertOk()
            ->assertJsonPath('data.cpf_masked', '***.982.247-**')
            ->assertJsonMissingPath('data.id')
            ->assertJsonMissingPath('data.cpf_encrypted')
            ->assertJsonMissingPath('data.password');
    }

    public function test_editar_dados_e_trocar_email_exige_nova_verificacao(): void
    {
        $user = User::factory()->create();
        $this->loginAs($user)->api('PATCH', 'me', ['name' => 'Novo Nome', 'email' => 'novo@example.com', 'current_password' => UserFactory::PASSWORD])
            ->assertOk()->assertJsonPath('user.name', 'Novo Nome')->assertJsonPath('user.email_verified', false);
    }

    public function test_trocar_email_exige_a_senha_atual(): void
    {
        $user = User::factory()->create(['email' => 'antigo@example.com']);

        $this->loginAs($user)->api('PATCH', 'me', ['email' => 'invasor@example.com'])
            ->assertStatus(422)->assertJsonValidationErrors('current_password');
        $this->api('PATCH', 'me', ['email' => 'invasor@example.com', 'current_password' => 'senhaErrada123'])
            ->assertStatus(422)->assertJsonValidationErrors('current_password');

        $this->assertSame('antigo@example.com', $user->fresh()->email);
    }

    public function test_editar_outros_dados_nao_pede_senha(): void
    {
        $user = User::factory()->create(['email' => 'mesmo@example.com']);
        $this->loginAs($user)->api('PATCH', 'me', ['name' => 'Outro Nome', 'email' => 'MESMO@example.com'])
            ->assertOk()->assertJsonPath('user.email_verified', true);
    }

    public function test_trocar_email_avisa_o_endereco_antigo(): void
    {
        Mail::fake();
        $user = User::factory()->create(['email' => 'antigo@example.com']);

        $this->loginAs($user)->api('PATCH', 'me', ['email' => 'novo@example.com', 'current_password' => UserFactory::PASSWORD])->assertOk();

        Mail::assertQueued(SecurityNoticeMail::class, fn (SecurityNoticeMail $mail) => $mail->hasTo('antigo@example.com')
            && str_contains(implode(' ', $mail->paragraphs), 'no**@example.com'));
    }

    public function test_campos_protegidos_nao_vem_da_requisicao(): void
    {
        $user = User::factory()->create();
        $this->loginAs($user)->api('PATCH', 'me', ['role_id' => 1, 'status' => 'suspended', 'must_change_password' => true])->assertOk();

        $fresh = $user->fresh();
        $this->assertNull($fresh->role_id);
        $this->assertSame('active', $fresh->status->value);
        $this->assertFalse($fresh->must_change_password);
    }

    public function test_trocar_senha_desconecta_os_outros_aparelhos(): void
    {
        $user = User::factory()->create();
        $user->createToken('outro aparelho');
        $this->loginAs($user);

        $this->api('PUT', 'me/password', ['current_password' => 'errada', 'password' => 'novaSenha123', 'password_confirmation' => 'novaSenha123'])
            ->assertStatus(422);
        $this->api('PUT', 'me/password', ['current_password' => UserFactory::PASSWORD, 'password' => 'novaSenha123', 'password_confirmation' => 'novaSenha123'])
            ->assertOk()->assertJsonPath('message', 'Senha alterada. Os outros aparelhos foram desconectados.');

        $this->assertSame(1, $user->tokens()->count());
        $this->api('GET', 'me')->assertOk();
    }

    public function test_aparelhos_conectados_e_acesso_ao_aparelho_de_outro_usuario(): void
    {
        $user = User::factory()->create();
        $other = User::factory()->create();
        $otherToken = $other->createToken('do outro')->accessToken;
        $user->createToken('tablet');
        $this->loginAs($user, 'Celular');

        $list = $this->api('GET', 'me/devices')->assertOk()->assertJsonCount(2, 'data');
        $this->assertTrue(collect($list->json('data'))->firstWhere('name', 'Celular')['is_current']);

        // IDOR: não encerra o aparelho de outro usuário.
        $this->api('DELETE', 'me/devices/'.$otherToken->uuid)->assertForbidden();
        $this->assertSame(1, $other->tokens()->count());

        $this->api('DELETE', 'me/devices')->assertOk();
        $this->assertSame(1, $user->tokens()->count());
    }

    public function test_troca_de_senha_obrigatoria_bloqueia_o_resto(): void
    {
        $user = User::factory()->create();
        $user->forceFill(['must_change_password' => true])->save();
        $this->loginAs($user);

        $this->api('GET', 'me')->assertOk()->assertJsonPath('data.must_change_password', true);
        $this->api('GET', 'me/devices')->assertForbidden()->assertJsonPath('code', 'password_change_required');

        $this->api('PUT', 'me/password', ['current_password' => UserFactory::PASSWORD, 'password' => 'novaSenha123', 'password_confirmation' => 'novaSenha123'])->assertOk();
        $this->api('GET', 'me/devices')->assertOk();
    }

    public function test_configurar_e_desligar_2fa_de_cidadao(): void
    {
        $user = User::factory()->create();
        $this->loginAs($user);

        $setup = $this->api('POST', 'me/two-factor')->assertOk()->assertJsonStructure(['secret', 'otpauth_url']);
        $this->api('POST', 'me/two-factor/confirm', ['code' => '000000'])->assertStatus(422);

        $code = app(Google2FA::class)->getCurrentOtp($setup->json('secret'));
        $codes = $this->api('POST', 'me/two-factor/confirm', ['code' => $code])->assertOk()->json('recovery_codes');
        $this->assertCount(8, $codes);
        $this->assertTrue($user->fresh()->hasTwoFactorEnabled());

        // Gerar novos códigos exige senha confirmada.
        $this->api('POST', 'me/two-factor/recovery-codes')->assertStatus(423);
        $this->api('POST', 'me/confirm-password', ['password' => UserFactory::PASSWORD])->assertOk();
        $this->api('POST', 'me/two-factor/recovery-codes')->assertOk()->assertJsonCount(8, 'recovery_codes');

        $this->api('DELETE', 'me/two-factor', ['password' => UserFactory::PASSWORD])->assertOk();
        $this->assertFalse($user->fresh()->hasTwoFactorEnabled());
    }

    public function test_administrador_nao_desliga_2fa(): void
    {
        $admin = $this->admin();
        $this->loginAs($admin)->api('DELETE', 'me/two-factor', ['password' => 'senhaDeAdmin12345'])->assertForbidden();
    }

    public function test_excluir_conta_anonimiza_e_recusa_pendentes(): void
    {
        $user = User::factory()->create(['email' => 'apagar@example.com', 'phone' => '88999990000']);
        $user->forceFill(['cpf_encrypted' => '52998224725', 'cpf_hash' => Cpf::hash('52998224725')])->save();
        $user->consents()->create(['consent_type' => 'terms_of_use', 'document_version' => '0.1', 'granted_at' => now()]);
        app(TwoFactorService::class)->start($user);

        $category = WasteCategory::query()->firstOrFail();
        $approved = CollectionPoint::factory()->accepting($category)->create(['submitted_by_user_id' => $user->id]);
        $pending = CollectionPoint::factory()->pending($user)->accepting($category)->create();

        $this->loginAs($user);
        $this->api('DELETE', 'me', ['password' => 'errada'])->assertStatus(422);
        $this->api('DELETE', 'me', ['password' => UserFactory::PASSWORD])->assertOk()->assertJsonPath('message', 'Sua conta foi excluída.');

        $fresh = User::withTrashed()->find($user->id);
        $this->assertNotNull($fresh->deleted_at);
        $this->assertSame('Conta excluída', $fresh->name);
        $this->assertStringEndsWith('@anonimizado.invalid', $fresh->email);
        $this->assertNull($fresh->phone);
        $this->assertNull($fresh->cpf_hash);
        $this->assertNull($fresh->cpf_encrypted);
        $this->assertNull($fresh->two_factor_secret);
        $this->assertSame(0, $fresh->tokens()->count());
        $this->assertSame(1, $fresh->consents()->count(), 'Consentimentos são mantidos como prova.');

        $this->assertNull($approved->fresh()->submitted_by_user_id);
        $this->assertSame(CollectionPointStatus::Rejected, $pending->fresh()->status);
        $this->assertNull($pending->fresh()->submitted_by_user_id);

        $this->api('GET', 'me')->assertUnauthorized();
        $this->logoutClient()->api('POST', 'auth/login', ['identifier' => 'apagar@example.com', 'password' => UserFactory::PASSWORD, 'device_name' => 'x'])->assertStatus(422);
    }

    public function test_ultimo_super_administrador_nao_exclui_a_conta(): void
    {
        $admin = $this->admin();
        $this->loginAs($admin)->api('DELETE', 'me', ['password' => 'senhaDeAdmin12345'])
            ->assertStatus(409)->assertJsonPath('code', 'last_system_admin');
    }

    public function test_textos_legais_publicos(): void
    {
        $this->api('GET', 'legal/terms-of-use')->assertOk()->assertJsonPath('data.version', '0.1');
        $this->api('GET', 'legal/privacy-policy')->assertOk()->assertJsonPath('data.title', 'Política de privacidade');
        $this->api('GET', 'legal/outro')->assertNotFound();
    }
}
