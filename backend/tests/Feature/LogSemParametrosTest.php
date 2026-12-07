<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Support\Facades\Log;
use Tests\TestCase;

class LogSemParametrosTest extends TestCase
{
    public function test_senha_digitada_no_login_nao_vai_para_o_log(): void
    {
        $path = storage_path('logs/teste-sem-parametros.log');
        @unlink($path);
        config(['logging.channels.teste' => ['driver' => 'single', 'path' => $path], 'logging.default' => 'teste']);
        Log::forgetChannel();

        try {
            User::factory()->create(['email' => 'log@example.com']);
            $this->api('POST', 'auth/login', ['identifier' => 'log@example.com', 'password' => 'SenhaSecretaDigitada987', 'device_name' => 'x'])
                ->assertStatus(422)->assertJsonPath('message', 'E-mail/CPF ou senha incorretos.');

            $this->assertFileExists($path, 'O erro de login deveria ser registrado.');
            $log = file_get_contents($path);
            $this->assertStringContainsString('[stacktrace]', $log);
            $this->assertStringNotContainsString('SenhaSecretaDigitada987', $log);
            $this->assertStringNotContainsString('log@example.com', $log);
        } finally {
            @unlink($path);
        }
    }

    public function test_erros_nao_guardam_valores_dos_parametros(): void
    {
        $this->assertSame('1', ini_get('zend.exception_ignore_args'));

        $throw = function (string $segredo): void {
            throw new \RuntimeException('falhou');
        };

        try {
            $throw('valor-que-nao-pode-aparecer');
        } catch (\RuntimeException $e) {
            $this->assertStringNotContainsString('valor-que-nao-pode-aparecer', $e->getTraceAsString());
            foreach ($e->getTrace() as $frame) {
                $this->assertArrayNotHasKey('args', $frame);
            }
        }
    }
}
