<?php

namespace Tests\Feature;

use App\Enums\ConsentType;
use App\Enums\VerificationPurpose;
use App\Mail\SecurityNoticeMail;
use App\Mail\VerificationCodeMail;
use App\Models\AdminActivityLog;
use App\Models\User;
use App\Models\VerificationCode;
use App\Services\Auth\TwoFactorService;
use App\Support\Cpf;
use Database\Factories\UserFactory;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Facades\Route;
use PragmaRX\Google2FA\Google2FA;
use Tests\TestCase;

class AuthTest extends TestCase
{
    private function registerPayload(array $override = []): array
    {
        return array_merge([
            'name' => 'Cidadã de Exemplo',
            'email' => 'cidada@example.com',
            'cpf' => '529.982.247-25',
            'password' => 'senhaBoa123',
            'password_confirmation' => 'senhaBoa123',
            'accept_terms' => true,
            'accept_privacy' => true,
            'communications' => true,
            'device_name' => 'Android de teste',
        ], $override);
    }

    public function test_cadastro_registra_consentimentos_e_envia_codigo(): void
    {
        $response = $this->api('POST', 'auth/register', $this->registerPayload());

        $response->assertCreated()
            ->assertJsonPath('user.email', 'cidada@example.com')
            ->assertJsonPath('user.email_verified', false)
            ->assertJsonPath('user.cpf_masked', '***.982.247-**')
            ->assertJsonMissingPath('user.id');
        $this->assertNotEmpty($response->json('token'));

        $user = User::query()->where('email', 'cidada@example.com')->firstOrFail();
        $this->assertSame(Cpf::hash('52998224725'), $user->cpf_hash);
        $this->assertNotSame('52998224725', $user->getRawOriginal('cpf_encrypted'));
        $this->assertEqualsCanonicalizing(
            ['terms_of_use', 'privacy_policy', 'communications'],
            $user->consents->map(fn ($c) => $c->consent_type->value)->all(),
        );
        $this->assertSame('0.1', $user->consents->first()->document_version);
        Mail::assertQueued(VerificationCodeMail::class);
    }

    public function test_cadastro_valida_cpf_termos_senha_e_duplicidade(): void
    {
        User::factory()->create(['email' => 'cidada@example.com']);

        $this->api('POST', 'auth/register', $this->registerPayload([
            'cpf' => '111.111.111-11', 'accept_terms' => false, 'password' => 'curta', 'password_confirmation' => 'curta',
        ]))->assertUnprocessable()->assertJsonValidationErrors(['cpf', 'accept_terms', 'password', 'email']);
    }

    public function test_login_por_email_e_por_cpf(): void
    {
        $this->api('POST', 'auth/register', $this->registerPayload())->assertCreated();

        $this->api('POST', 'auth/login', ['identifier' => 'CIDADA@example.com', 'password' => 'senhaBoa123', 'device_name' => 'PC'])
            ->assertOk()->assertJsonPath('two_factor_required', false)->assertJsonStructure(['token', 'user']);

        $this->api('POST', 'auth/login', ['identifier' => '52998224725', 'password' => 'senhaBoa123', 'device_name' => 'PC'])
            ->assertOk()->assertJsonStructure(['token']);
    }

    public function test_mesma_mensagem_para_usuario_inexistente_e_senha_errada(): void
    {
        User::factory()->create(['email' => 'existe@example.com']);

        $a = $this->api('POST', 'auth/login', ['identifier' => 'existe@example.com', 'password' => 'errada123', 'device_name' => 'x']);
        $b = $this->api('POST', 'auth/login', ['identifier' => 'naoexiste@example.com', 'password' => 'errada123', 'device_name' => 'x']);

        $a->assertStatus(422)->assertJsonPath('message', 'E-mail/CPF ou senha incorretos.');
        $b->assertStatus(422)->assertJsonPath('message', 'E-mail/CPF ou senha incorretos.');
    }

    /** Login a partir de um IP específico (para escapar do limite por identificador + IP). */
    private function loginFrom(string $ip, string $identifier, string $password)
    {
        $this->withServerVariables(['REMOTE_ADDR' => $ip]);

        return $this->api('POST', 'auth/login', ['identifier' => $identifier, 'password' => $password, 'device_name' => 'x']);
    }

    public function test_conta_de_cidadao_bloqueia_apos_5_erros_mesmo_trocando_de_ip(): void
    {
        User::factory()->create(['email' => 'cidadao@example.com']);
        for ($i = 0; $i < 5; $i++) {
            $this->loginFrom("10.1.0.{$i}", 'cidadao@example.com', 'errada123')->assertStatus(422);
        }

        $this->loginFrom('10.1.0.50', 'cidadao@example.com', UserFactory::PASSWORD)
            ->assertStatus(429)->assertJsonPath('code', 'account_locked');

        $this->travel(16)->minutes();
        $this->loginFrom('10.1.0.51', 'cidadao@example.com', UserFactory::PASSWORD)->assertOk();
    }

    public function test_bloqueio_nao_revela_se_a_conta_existe(): void
    {
        User::factory()->create(['email' => 'existe@example.com']);
        foreach (['existe@example.com', 'nao-existe@example.com'] as $identifier) {
            for ($i = 0; $i < 5; $i++) {
                $this->loginFrom("10.2.0.{$i}", $identifier, 'errada123')->assertStatus(422);
            }
            $this->loginFrom('10.2.0.50', $identifier, 'errada123')
                ->assertStatus(429)->assertJsonPath('code', 'account_locked');
        }
    }

    public function test_login_certo_zera_os_erros_da_conta(): void
    {
        User::factory()->create(['email' => 'cidadao@example.com']);
        for ($i = 0; $i < 4; $i++) {
            $this->loginFrom("10.3.0.{$i}", 'cidadao@example.com', 'errada123')->assertStatus(422);
        }
        $this->loginFrom('10.3.0.10', 'cidadao@example.com', UserFactory::PASSWORD)->assertOk();

        for ($i = 0; $i < 4; $i++) {
            $this->loginFrom("10.3.1.{$i}", 'cidadao@example.com', 'errada123')->assertStatus(422);
        }
        $this->loginFrom('10.3.1.10', 'cidadao@example.com', UserFactory::PASSWORD)->assertOk();
    }

    public function test_limite_de_tentativas_de_login(): void
    {
        User::factory()->create(['email' => 'alvo@example.com']);
        for ($i = 0; $i < 5; $i++) {
            $this->api('POST', 'auth/login', ['identifier' => 'alvo@example.com', 'password' => 'errada123', 'device_name' => 'x'])->assertStatus(422);
        }

        $this->api('POST', 'auth/login', ['identifier' => 'alvo@example.com', 'password' => UserFactory::PASSWORD, 'device_name' => 'x'])
            ->assertStatus(429)->assertJsonPath('code', 'too_many_attempts');
    }

    public function test_x_forwarded_for_forjado_nao_escapa_do_limite_de_login(): void
    {
        config(['ecomap.trusted_proxies' => null]);
        User::factory()->create(['email' => 'alvo@example.com']);
        for ($i = 0; $i < 5; $i++) {
            $this->withHeader('X-Forwarded-For', "10.9.{$i}.1");
            $this->api('POST', 'auth/login', ['identifier' => 'alvo@example.com', 'password' => 'errada123', 'device_name' => 'x'])->assertStatus(422);
        }

        $this->withHeader('X-Forwarded-For', '10.9.99.1');
        $this->api('POST', 'auth/login', ['identifier' => 'alvo@example.com', 'password' => 'errada123', 'device_name' => 'x'])
            ->assertStatus(429)->assertJsonPath('code', 'too_many_attempts');
    }

    public function test_x_forwarded_for_so_vale_vindo_de_proxy_confiavel(): void
    {
        Route::get('/_teste/ip', fn (Request $request) => response()->json(['ip' => $request->ip()]));

        config(['ecomap.trusted_proxies' => null]);
        $this->withHeader('X-Forwarded-For', '10.9.0.1')->getJson('/_teste/ip')->assertJsonPath('ip', '127.0.0.1');

        // Atrás de um proxy confiável, o IP real do cliente vem do cabeçalho.
        config(['ecomap.trusted_proxies' => '127.0.0.1']);
        $this->withHeader('X-Forwarded-For', '10.9.0.1')->getJson('/_teste/ip')->assertJsonPath('ip', '10.9.0.1');
    }

    public function test_resposta_nao_revela_a_versao_do_php(): void
    {
        $this->api('GET', 'waste-categories')->assertOk()->assertHeaderMissing('X-Powered-By');
    }

    public function test_usuario_suspenso_nao_entra_e_recebe_403_com_token(): void
    {
        $user = User::factory()->create(['email' => 'susp@example.com']);
        $this->loginAs($user);
        $user->forceFill(['status' => 'suspended'])->save();

        $this->api('GET', 'me')->assertForbidden()->assertJsonPath('code', 'account_suspended');
        $this->logoutClient()->api('POST', 'auth/login', ['identifier' => 'susp@example.com', 'password' => UserFactory::PASSWORD, 'device_name' => 'x'])
            ->assertForbidden();
    }

    public function test_acesso_negado_sem_token(): void
    {
        $this->api('GET', 'me')->assertUnauthorized()->assertJsonPath('code', 'unauthenticated');
        $this->api('GET', 'me/collection-point-suggestions')->assertUnauthorized();
        $this->api('GET', 'admin/dashboard')->assertUnauthorized();
    }

    public function test_logout_revoga_o_token(): void
    {
        $user = User::factory()->create();
        $this->loginAs($user)->api('POST', 'auth/logout')->assertOk();
        $this->assertSame(0, $user->tokens()->count());
        $this->api('GET', 'me')->assertUnauthorized();
    }

    public function test_token_de_cidadao_expira_em_30_dias(): void
    {
        $user = User::factory()->create(['email' => 'exp@example.com']);
        $this->api('POST', 'auth/login', ['identifier' => 'exp@example.com', 'password' => UserFactory::PASSWORD, 'device_name' => 'x'])->assertOk();

        $token = $user->tokens()->first();
        $this->assertTrue($token->expires_at->between(now()->addDays(29), now()->addDays(31)));
    }

    public function test_login_de_administrador_em_duas_etapas(): void
    {
        $admin = $this->admin();
        $admin->forceFill(['email' => 'adm@example.com'])->save();

        $first = $this->api('POST', 'auth/login', ['identifier' => 'adm@example.com', 'password' => 'senhaDeAdmin12345', 'device_name' => 'PC'])
            ->assertOk()->assertJsonPath('two_factor_required', true)->assertJsonMissingPath('token');
        $challenge = $first->json('challenge');

        $this->api('POST', 'auth/two-factor-challenge', ['challenge' => $challenge, 'code' => '000000'])
            ->assertStatus(422)->assertJsonPath('code', 'two_factor_invalid_code');

        $code = app(Google2FA::class)->getCurrentOtp($admin->two_factor_secret);
        $ok = $this->api('POST', 'auth/two-factor-challenge', ['challenge' => $challenge, 'code' => $code])
            ->assertOk()->assertJsonStructure(['token']);

        // Token de administrador: 8 horas.
        $this->assertTrue($admin->tokens()->first()->expires_at->lte(now()->addHours(8)->addMinute()));
        // O desafio é de uso único.
        $this->api('POST', 'auth/two-factor-challenge', ['challenge' => $challenge, 'code' => $code])->assertStatus(422);
        $this->assertTrue(AdminActivityLog::query()->where('action', 'auth.login_succeeded')->exists());
        $this->assertNotEmpty($ok->json('token'));
    }

    public function test_desafio_expira_em_5_minutos(): void
    {
        $admin = $this->admin();
        $challenge = $this->api('POST', 'auth/login', ['identifier' => $admin->email, 'password' => 'senhaDeAdmin12345', 'device_name' => 'PC'])->json('challenge');

        $this->travel(6)->minutes();
        $code = app(Google2FA::class)->getCurrentOtp($admin->two_factor_secret);
        $this->api('POST', 'auth/two-factor-challenge', ['challenge' => $challenge, 'code' => $code])
            ->assertStatus(422)->assertJsonPath('code', 'challenge_expired');
    }

    public function test_codigo_de_recuperacao_tem_uso_unico(): void
    {
        $admin = $this->admin();
        $codes = app(TwoFactorService::class)->regenerateRecoveryCodes($admin);

        $challenge = $this->api('POST', 'auth/login', ['identifier' => $admin->email, 'password' => 'senhaDeAdmin12345', 'device_name' => 'PC'])->json('challenge');
        $this->api('POST', 'auth/two-factor-challenge', ['challenge' => $challenge, 'recovery_code' => $codes[0]])->assertOk();

        $challenge = $this->api('POST', 'auth/login', ['identifier' => $admin->email, 'password' => 'senhaDeAdmin12345', 'device_name' => 'PC'])->json('challenge');
        $this->api('POST', 'auth/two-factor-challenge', ['challenge' => $challenge, 'recovery_code' => $codes[0]])->assertStatus(422);
    }

    public function test_bloqueio_de_administrador_apos_5_erros(): void
    {
        $admin = $this->admin();
        for ($i = 0; $i < 5; $i++) {
            $this->api('POST', 'auth/login', ['identifier' => $admin->email, 'password' => 'erradaErrada1', 'device_name' => 'PC'])->assertStatus(422);
            // Limpa o limite por IP para isolar o bloqueio da conta.
            Cache::forget('login:'.sha1(mb_strtolower($admin->email).'|127.0.0.1').':blocked_until');
        }

        $this->api('POST', 'auth/login', ['identifier' => $admin->email, 'password' => 'senhaDeAdmin12345', 'device_name' => 'PC'])
            ->assertStatus(429)->assertJsonPath('code', 'account_locked');
        $this->assertTrue(AdminActivityLog::query()->where('action', 'auth.account_locked')->exists());
        $this->assertSame(5, AdminActivityLog::query()->where('action', 'auth.login_failed')->count());
    }

    public function test_alerta_de_novo_aparelho_para_administrador(): void
    {
        $admin = $this->admin();
        $login = function (string $device) use ($admin) {
            $challenge = $this->api('POST', 'auth/login', ['identifier' => $admin->email, 'password' => 'senhaDeAdmin12345', 'device_name' => $device])->json('challenge');
            // O código TOTP não pode ser reutilizado; o teste libera a janela entre os dois logins.
            Cache::forget("2fa-last-timestamp:{$admin->id}");
            $code = app(Google2FA::class)->getCurrentOtp($admin->two_factor_secret);
            $this->api('POST', 'auth/two-factor-challenge', ['challenge' => $challenge, 'code' => $code])->assertOk();
        };

        $login('PC do escritório');
        Mail::assertNotQueued(SecurityNoticeMail::class);
        $login('Celular novo');
        Mail::assertQueued(SecurityNoticeMail::class);
    }

    public function test_verificacao_de_email_com_codigo(): void
    {
        $user = User::factory()->unverified()->create();
        $this->loginAs($user);

        $this->api('POST', 'auth/email/resend')->assertOk();
        $code = null;
        Mail::assertQueued(VerificationCodeMail::class, function ($mail) use (&$code) {
            $code = $mail->code;

            return true;
        });

        $wrong = $code === '000000' ? '111111' : '000000';
        $this->api('POST', 'auth/email/verify', ['code' => $wrong])
            ->assertStatus(422)->assertJsonPath('message', 'Código incorreto. Você tem mais 4 tentativas.');

        $this->api('POST', 'auth/email/verify', ['code' => $code])->assertOk()->assertJsonPath('user.email_verified', true);
        $this->assertNotNull($user->fresh()->email_verified_at);
    }

    public function test_codigo_expirado_reutilizado_e_limite_de_reenvio(): void
    {
        $user = User::factory()->unverified()->create();
        $this->loginAs($user);

        $this->api('POST', 'auth/email/resend')->assertOk();
        $this->api('POST', 'auth/email/resend')->assertStatus(429)->assertJsonPath('code', 'code_resend_limited');

        $code = null;
        Mail::assertQueued(VerificationCodeMail::class, function ($mail) use (&$code) {
            $code = $mail->code;

            return true;
        });

        $this->travel(16)->minutes();
        $this->api('POST', 'auth/email/verify', ['code' => $code])
            ->assertStatus(422)->assertJsonPath('message', 'Este código expirou. Peça um novo.');
    }

    public function test_codigo_invalidado_apos_5_tentativas(): void
    {
        $user = User::factory()->unverified()->create();
        $this->loginAs($user);
        $this->api('POST', 'auth/email/resend')->assertOk();
        $code = null;
        Mail::assertQueued(VerificationCodeMail::class, function ($mail) use (&$code) {
            $code = $mail->code;

            return true;
        });
        $wrong = $code === '000000' ? '111111' : '000000';

        for ($i = 0; $i < 5; $i++) {
            $this->api('POST', 'auth/email/verify', ['code' => $wrong])->assertStatus(422);
        }
        $this->api('POST', 'auth/email/verify', ['code' => $code])->assertStatus(422);
        $this->assertNull($user->fresh()->email_verified_at);
        $this->assertNotNull(VerificationCode::query()->first()->used_at);
    }

    public function test_redefinicao_de_senha_resposta_unica_e_revoga_tokens(): void
    {
        $user = User::factory()->create(['email' => 'reset@example.com']);
        $user->createToken('antigo');

        $msg = 'Se existir uma conta com esses dados, enviamos um código para o e-mail cadastrado.';
        $this->api('POST', 'auth/password/forgot', ['identifier' => 'naoexiste@example.com'])->assertOk()->assertJsonPath('message', $msg);
        $this->api('POST', 'auth/password/forgot', ['identifier' => 'reset@example.com'])->assertOk()->assertJsonPath('message', $msg);

        $code = null;
        Mail::assertQueued(VerificationCodeMail::class, function ($mail) use (&$code) {
            $code = $mail->code;

            return true;
        });

        $this->api('POST', 'auth/password/reset', [
            'identifier' => 'reset@example.com', 'code' => $code, 'password' => 'novaSenha456', 'password_confirmation' => 'novaSenha456',
        ])->assertOk()->assertJsonPath('message', 'Senha alterada. Entre com a nova senha.');

        $this->assertSame(0, $user->tokens()->count());
        $this->api('POST', 'auth/login', ['identifier' => 'reset@example.com', 'password' => 'novaSenha456', 'device_name' => 'x'])->assertOk();

        // Código já usado não vale de novo.
        $this->api('POST', 'auth/password/reset', [
            'identifier' => 'reset@example.com', 'code' => $code, 'password' => 'outraSenha789', 'password_confirmation' => 'outraSenha789',
        ])->assertStatus(422);
    }

    public function test_redefinir_a_senha_libera_a_conta_bloqueada(): void
    {
        User::factory()->create(['email' => 'presa@example.com']);
        for ($i = 0; $i < 5; $i++) {
            $this->loginFrom("10.4.0.{$i}", 'presa@example.com', 'errada123')->assertStatus(422);
        }
        $this->loginFrom('10.4.0.50', 'presa@example.com', 'errada123')->assertStatus(429);

        $this->api('POST', 'auth/password/forgot', ['identifier' => 'presa@example.com'])->assertOk();
        $code = null;
        Mail::assertQueued(VerificationCodeMail::class, function ($mail) use (&$code) {
            $code = $mail->code;

            return true;
        });
        $this->api('POST', 'auth/password/reset', [
            'identifier' => 'presa@example.com', 'code' => $code, 'password' => 'novaSenha456', 'password_confirmation' => 'novaSenha456',
        ])->assertOk();

        $this->loginFrom('10.4.0.51', 'presa@example.com', 'novaSenha456')->assertOk();
    }

    public function test_desbloqueio_pelo_codigo_do_email_mostra_os_aparelhos(): void
    {
        User::factory()->create(['email' => 'presa@example.com']);
        for ($i = 0; $i < 5; $i++) {
            $this->withServerVariables(['REMOTE_ADDR' => "10.5.0.{$i}"]);
            $this->api('POST', 'auth/login', ['identifier' => 'presa@example.com', 'password' => 'errada123', 'device_name' => 'Celular do invasor'])->assertStatus(422);
        }
        $this->loginFrom('10.5.0.50', 'presa@example.com', UserFactory::PASSWORD)
            ->assertStatus(429)->assertJsonPath('code', 'account_locked')->assertJsonPath('unlock_available', true);

        $msg = 'Se a conta existir e estiver bloqueada, enviamos um código para o e-mail cadastrado.';
        $this->api('POST', 'auth/unlock/request', ['identifier' => 'presa@example.com'])->assertOk()->assertJsonPath('message', $msg);

        $code = null;
        Mail::assertQueued(VerificationCodeMail::class, function (VerificationCodeMail $mail) use (&$code) {
            $code = $mail->code;

            return $mail->purpose === VerificationPurpose::AccountUnlock
                && ($mail->attempts[0]['device_name'] ?? null) === 'Celular do invasor';
        });

        $this->api('POST', 'auth/unlock', ['identifier' => 'presa@example.com', 'code' => $code])
            ->assertOk()
            ->assertJsonCount(5, 'attempts')
            ->assertJsonPath('attempts.0.device_name', 'Celular do invasor')
            ->assertJsonPath('attempts.0.ip', '10.5.0.0');

        $this->loginFrom('10.5.0.51', 'presa@example.com', UserFactory::PASSWORD)->assertOk();
    }

    public function test_pedido_de_desbloqueio_nao_revela_nada(): void
    {
        User::factory()->create(['email' => 'livre@example.com']);
        $msg = 'Se a conta existir e estiver bloqueada, enviamos um código para o e-mail cadastrado.';

        $this->api('POST', 'auth/unlock/request', ['identifier' => 'nao-existe@example.com'])->assertOk()->assertJsonPath('message', $msg);
        $this->api('POST', 'auth/unlock/request', ['identifier' => 'livre@example.com'])->assertOk()->assertJsonPath('message', $msg);
        Mail::assertNotQueued(VerificationCodeMail::class);

        $this->api('POST', 'auth/unlock', ['identifier' => 'nao-existe@example.com', 'code' => '123456'])
            ->assertStatus(422)->assertJsonPath('code', 'code_invalid');
    }

    public function test_consentimento_de_comunicacoes_pode_ser_revogado(): void
    {
        $user = User::factory()->create();
        $user->consents()->create(['consent_type' => ConsentType::Communications, 'document_version' => '0.1', 'granted_at' => now()]);
        $this->loginAs($user);

        $this->api('PATCH', 'me/consents/communications', ['granted' => false])->assertOk();
        $this->assertNotNull($user->consents()->first()->revoked_at);
        $this->api('PATCH', 'me/consents/terms_of_use', ['granted' => false])->assertStatus(422);
        $this->assertSame(1, $user->consents()->count(), 'Consentimentos nunca são apagados.');
    }
}
