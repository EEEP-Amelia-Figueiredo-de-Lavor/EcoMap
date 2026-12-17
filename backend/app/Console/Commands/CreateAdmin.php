<?php

namespace App\Console\Commands;

use App\Models\Role;
use App\Models\User;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\Validator;
use Illuminate\Support\Str;

/**
 * Cria um super administrador, ou promove uma conta existente, direto no
 * servidor. A senha nunca vai na linha de comando (ficaria no histórico):
 * é digitada sem eco ou gerada, e a gerada precisa ser trocada no 1º acesso.
 */
class CreateAdmin extends Command
{
    protected $signature = 'ecomap:admin
        {email : E-mail da conta}
        {--name= : Nome (só para conta nova; padrão "Administrador")}
        {--promote : Promove a super administrador uma conta que já existe}
        {--generate-password : Gera a senha em vez de pedir (obrigatório fora do terminal interativo)}';

    protected $description = 'Cria um super administrador ou promove uma conta existente.';

    public function handle(): int
    {
        $email = mb_strtolower(trim((string) $this->argument('email')));
        if (Validator::make(['email' => $email], ['email' => ['required', 'email:rfc']])->fails()) {
            $this->error('E-mail inválido.');

            return self::FAILURE;
        }

        $roleId = Role::query()->where('name', Role::SUPER_ADMIN)->value('id');
        if ($roleId === null) {
            $this->error('Perfil "'.Role::SUPER_ADMIN.'" não existe. Rode antes: php artisan db:seed --force');

            return self::FAILURE;
        }

        $user = User::withTrashed()->where('email', $email)->first();

        return $user === null
            ? $this->create($email, $roleId)
            : $this->promote($user, $roleId);
    }

    private function create(string $email, int $roleId): int
    {
        $generated = $this->option('generate-password') || ! $this->input->isInteractive();
        $password = $generated ? Str::password(16, symbols: false) : $this->askPassword();
        if ($password === null) {
            return self::FAILURE;
        }

        $user = new User([
            'name' => trim((string) $this->option('name')) ?: 'Administrador',
            'email' => $email,
            'password' => $password,
        ]);
        $user->forceFill([
            'role_id' => $roleId,
            'email_verified_at' => now(),
            // Senha gerada aparece no terminal: o app obriga a trocar no 1º acesso.
            'must_change_password' => $generated,
        ])->save();

        $this->info("Super administrador criado: {$email}");
        if ($generated) {
            $this->line("Senha provisória (mostrada só agora): {$password}");
            $this->line('No primeiro acesso, o app pede para trocar a senha.');
        }

        return self::SUCCESS;
    }

    private function promote(User $user, int $roleId): int
    {
        if ($user->trashed()) {
            $this->error('Essa conta foi excluída. Use outro e-mail.');

            return self::FAILURE;
        }
        if ($user->role_id === $roleId) {
            $this->info("{$user->email} já é super administrador.");

            return self::SUCCESS;
        }
        if (! $this->option('promote')) {
            $this->error("Já existe uma conta com {$user->email}. Para torná-la super administrador, rode de novo com --promote.");

            return self::FAILURE;
        }

        $user->forceFill(['role_id' => $roleId])->save();
        $user->tokens()->delete();
        $this->info("{$user->email} agora é super administrador. A senha continua a mesma; entre de novo no app.");

        return self::SUCCESS;
    }

    private function askPassword(): ?string
    {
        $password = (string) $this->secret('Senha (12+ caracteres, com letras e números)');
        $rules = ['required', 'string', 'min:12', 'regex:/[A-Za-z]/', 'regex:/\d/'];
        if (Validator::make(['password' => $password], ['password' => $rules])->fails()) {
            $this->error('Senha fraca: use 12 ou mais caracteres, com letras e números.');

            return null;
        }
        if ((string) $this->secret('Repita a senha') !== $password) {
            $this->error('As senhas não conferem.');

            return null;
        }

        return $password;
    }
}
