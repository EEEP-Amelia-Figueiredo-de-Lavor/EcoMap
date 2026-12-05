<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('roles', function (Blueprint $table) {
            $table->comment('Perfis administrativos');
            $table->id()->comment('Identificador interno');
            $table->string('name', 80)->unique()->comment('Nome do perfil. Ex.: Super administrador, Moderador');
            $table->string('description', 255)->nullable()->comment('Descrição do perfil');
            $table->boolean('is_system')->default(false)->comment('Perfil protegido: não pode ser excluído nem ter permissões removidas pelo app');
            $table->dateTime('created_at')->nullable()->comment('Data de criação (UTC)');
            $table->dateTime('updated_at')->nullable()->comment('Data da última alteração (UTC)');
        });

        Schema::create('permissions', function (Blueprint $table) {
            $table->comment('Permissões granulares da área administrativa');
            $table->id()->comment('Identificador interno');
            $table->string('slug', 120)->unique()->comment('Identificador da permissão. Ex.: collection_points.review');
            $table->string('group', 60)->comment('Agrupamento na tela de permissões');
            $table->string('description', 255)->nullable()->comment('Descrição da permissão');
            $table->dateTime('created_at')->nullable()->comment('Data de criação (UTC)');
            $table->dateTime('updated_at')->nullable()->comment('Data da última alteração (UTC)');
        });

        Schema::create('role_permissions', function (Blueprint $table) {
            $table->comment('Concessão de permissões aos perfis (pivô)');
            $table->foreignId('role_id')->comment('Perfil')->constrained('roles')->cascadeOnDelete();
            $table->foreignId('permission_id')->comment('Permissão concedida')->constrained('permissions')->cascadeOnDelete();
            $table->primary(['role_id', 'permission_id']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('role_permissions');
        Schema::dropIfExists('permissions');
        Schema::dropIfExists('roles');
    }
};
