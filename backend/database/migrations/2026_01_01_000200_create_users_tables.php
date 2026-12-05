<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('users', function (Blueprint $table) {
            $table->comment('Cidadãos e administradores (administrador = usuário com perfil)');
            $table->id()->comment('Identificador interno');
            $table->uuid('uuid')->unique()->comment('Identificador público');
            $table->foreignId('role_id')->nullable()->comment('Perfil administrativo. Nulo = cidadão; preenchido = administrador')
                ->constrained('roles')->restrictOnDelete();
            $table->string('name', 150)->comment('Nome (dado pessoal)');
            $table->string('email', 190)->unique()->comment('E-mail (dado pessoal). Na anonimização, é substituído por hash');
            $table->dateTime('email_verified_at')->nullable()->comment('Data da verificação do e-mail (UTC)');
            $table->string('password', 255)->comment('Hash da senha (argon2id/bcrypt). Nunca em texto puro');
            $table->boolean('must_change_password')->default(false)->comment('Quando verdadeiro, o app só permite trocar a senha');
            $table->string('phone', 20)->nullable()->comment('Telefone (dado pessoal, opcional)');
            $table->text('cpf_encrypted')->nullable()->comment('CPF criptografado pela aplicação (opcional, dado pessoal)');
            $table->char('cpf_hash', 64)->nullable()->unique()->comment('HMAC-SHA256 do CPF normalizado, para login e unicidade');
            $table->text('two_factor_secret')->nullable()->comment('Segredo TOTP, criptografado pela aplicação');
            $table->text('two_factor_recovery_codes')->nullable()->comment('Códigos de recuperação do 2FA (hashes), criptografados');
            $table->dateTime('two_factor_confirmed_at')->nullable()->comment('Data de confirmação do 2FA. Obrigatório para administradores');
            $table->enum('status', ['active', 'suspended'])->default('active')->comment('Situação da conta');
            $table->dateTime('last_login_at')->nullable()->comment('Último login (UTC)');
            $table->dateTime('created_at')->nullable()->comment('Data de cadastro (UTC)');
            $table->dateTime('updated_at')->nullable()->comment('Data da última alteração (UTC)');
            $table->dateTime('deleted_at')->nullable()->comment('Exclusão lógica (conta excluída e anonimizada)');
        });

        Schema::create('user_consents', function (Blueprint $table) {
            $table->comment('Registro de consentimentos (LGPD). Registros nunca são apagados; revogação preenche revoked_at');
            $table->id()->comment('Identificador interno');
            $table->foreignId('user_id')->comment('Titular do consentimento')->constrained('users')->restrictOnDelete();
            $table->enum('consent_type', ['terms_of_use', 'privacy_policy', 'location', 'communications'])->comment('Tipo de consentimento');
            $table->string('document_version', 20)->comment('Versão do documento aceito');
            $table->dateTime('granted_at')->comment('Data do aceite (UTC)');
            $table->dateTime('revoked_at')->nullable()->comment('Data da revogação (UTC)');
            $table->string('ip_address', 45)->nullable()->comment('IP do aceite (IPv4/IPv6). Dado pessoal, sujeito a retenção');
            $table->dateTime('created_at')->nullable()->comment('Data de criação (UTC)');
            $table->dateTime('updated_at')->nullable()->comment('Data da última alteração (UTC)');
            $table->index(['user_id', 'consent_type']);
        });

        Schema::create('verification_codes', function (Blueprint $table) {
            $table->comment('Códigos de 6 dígitos enviados por e-mail (verificação de e-mail e redefinição de senha)');
            $table->id()->comment('Identificador interno');
            $table->foreignId('user_id')->comment('Usuário que recebeu o código')->constrained('users')->cascadeOnDelete();
            $table->enum('purpose', ['email_verification', 'password_reset'])->comment('Finalidade do código');
            $table->string('code_hash', 255)->comment('Hash do código. O código em si nunca é gravado');
            $table->unsignedTinyInteger('attempts')->default(0)->comment('Tentativas erradas');
            $table->dateTime('expires_at')->comment('Validade (15 minutos)');
            $table->dateTime('used_at')->nullable()->comment('Data de uso ou de invalidação');
            $table->dateTime('created_at')->nullable()->comment('Data de criação (UTC)');
            $table->dateTime('updated_at')->nullable()->comment('Data da última alteração (UTC)');
            $table->index(['user_id', 'purpose', 'created_at']);
        });

        Schema::create('personal_access_tokens', function (Blueprint $table) {
            $table->comment('Tokens de acesso do app (Sanctum), um por aparelho');
            $table->id()->comment('Identificador interno');
            $table->uuid('uuid')->unique()->comment('Identificador público do aparelho conectado');
            $table->string('tokenable_type', 255)->comment('Tipo do dono do token (modelo de usuário)');
            $table->unsignedBigInteger('tokenable_id')->comment('Usuário dono do token');
            $table->index(['tokenable_type', 'tokenable_id']);
            $table->string('name', 255)->comment('Nome do aparelho');
            $table->string('token', 64)->unique()->comment('Hash SHA-256 do token');
            $table->text('abilities')->nullable()->comment('Habilidades do token');
            $table->dateTime('last_used_at')->nullable()->comment('Último uso (UTC)');
            $table->dateTime('expires_at')->nullable()->index()->comment('Expiração (UTC)');
            $table->dateTime('created_at')->nullable()->comment('Data de criação (UTC)');
            $table->dateTime('updated_at')->nullable()->comment('Data da última alteração (UTC)');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('personal_access_tokens');
        Schema::dropIfExists('verification_codes');
        Schema::dropIfExists('user_consents');
        Schema::dropIfExists('users');
    }
};
