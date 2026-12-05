<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('collection_point_reviews', function (Blueprint $table) {
            $table->comment('Histórico append-only das avaliações de pontos de coleta');
            $table->id()->comment('Identificador interno');
            $table->foreignId('collection_point_id')->comment('Ponto avaliado')->constrained('collection_points')->restrictOnDelete();
            $table->foreignId('reviewer_user_id')->comment('Administrador que avaliou')->constrained('users')->restrictOnDelete();
            $table->enum('previous_status', ['pending', 'active', 'inactive', 'rejected'])->nullable()->comment('Situação anterior (nula na criação)');
            $table->enum('new_status', ['pending', 'active', 'inactive', 'rejected'])->comment('Nova situação');
            $table->enum('reason_code', ['duplicate', 'not_found', 'wrong_categories', 'insufficient_info', 'other'])->nullable()
                ->comment('Motivo padronizado da recusa. Obrigatório quando new_status = rejected');
            $table->foreignId('duplicate_of_collection_point_id')->nullable()->comment('Ponto já existente, quando o motivo é duplicidade')
                ->constrained('collection_points', indexName: 'cp_reviews_duplicate_of_foreign')->nullOnDelete();
            $table->text('comment')->nullable()->comment('Explicação ao cidadão. Obrigatória na recusa');
            $table->dateTime('created_at')->comment('Data da avaliação (UTC)');
            $table->index(['collection_point_id', 'created_at']);
            $table->index(['reviewer_user_id', 'created_at']);
        });

        Schema::create('admin_activity_logs', function (Blueprint $table) {
            $table->comment('Auditoria append-only das ações e eventos de login dos administradores (sem FK)');
            $table->id()->comment('Identificador interno');
            $table->unsignedBigInteger('user_id')->nullable()->comment('Administrador que agiu (sem FK, o log sobrevive ao usuário)');
            $table->string('user_email_snapshot', 190)->nullable()->comment('E-mail do autor no momento da ação');
            $table->string('action', 100)->comment('Ação. Ex.: collection_point.approved');
            $table->string('entity_type', 100)->nullable()->comment('Tipo da entidade afetada. Ex.: collection_points');
            $table->unsignedBigInteger('entity_id')->nullable()->comment('Identificador interno da entidade afetada');
            $table->json('changes')->nullable()->comment('Valores anterior/novo, sem campos sensíveis');
            $table->string('ip_address', 45)->nullable()->comment('IP de origem (dado pessoal, anonimizado após o prazo de retenção)');
            $table->string('user_agent', 255)->nullable()->comment('Aparelho e versão do app (anonimizado após o prazo de retenção)');
            $table->dateTime('created_at')->comment('Data do evento (UTC)');
            $table->index(['user_id', 'created_at']);
            $table->index(['entity_type', 'entity_id']);
            $table->index('action');
            $table->index('created_at');
        });

        Schema::create('content_categories', function (Blueprint $table) {
            $table->comment('Categorias de conteúdos educativos');
            $table->id()->comment('Identificador interno');
            $table->string('name', 120)->comment('Nome da categoria');
            $table->string('slug', 140)->unique()->comment('Identificador legível');
            $table->text('description')->nullable()->comment('Descrição');
            $table->boolean('is_active')->default(true)->comment('Categoria visível no app');
            $table->unsignedSmallInteger('sort_order')->default(0)->comment('Ordem de exibição');
            $table->dateTime('created_at')->nullable()->comment('Data de criação (UTC)');
            $table->dateTime('updated_at')->nullable()->comment('Data da última alteração (UTC)');
            $table->dateTime('deleted_at')->nullable()->comment('Exclusão lógica');
        });

        Schema::create('educational_contents', function (Blueprint $table) {
            $table->comment('Materiais educativos');
            $table->id()->comment('Identificador interno');
            $table->uuid('uuid')->unique()->comment('Identificador público');
            $table->foreignId('content_category_id')->comment('Categoria do conteúdo')->constrained('content_categories')->restrictOnDelete();
            $table->foreignId('created_by_user_id')->nullable()->comment('Administrador que criou')->constrained('users')->nullOnDelete();
            $table->foreignId('updated_by_user_id')->nullable()->comment('Último administrador que editou')->constrained('users')->nullOnDelete();
            $table->string('title', 200)->comment('Título');
            $table->string('slug', 220)->unique()->comment('Identificador legível usado na API');
            $table->string('summary', 500)->nullable()->comment('Resumo');
            $table->mediumText('body')->comment('Corpo em Markdown, renderizado no app sem HTML bruto');
            $table->string('cover_storage_key', 500)->nullable()->comment('Caminho da imagem de capa no storage');
            $table->string('source_reference', 500)->nullable()->comment('Fonte científica ou normativa. Obrigatória para publicar');
            $table->unsignedSmallInteger('reading_time_minutes')->nullable()->comment('Tempo estimado de leitura');
            $table->enum('status', ['draft', 'published', 'archived'])->default('draft')->comment('Situação: rascunho, publicado ou arquivado');
            $table->dateTime('published_at')->nullable()->comment('Data de publicação (UTC). Obrigatória quando publicado');
            $table->dateTime('created_at')->nullable()->comment('Data de criação (UTC)');
            $table->dateTime('updated_at')->nullable()->comment('Data da última alteração (UTC)');
            $table->dateTime('deleted_at')->nullable()->comment('Exclusão lógica');
            $table->index(['status', 'published_at']);
            $table->index(['content_category_id', 'status']);
            $table->fullText(['title', 'summary', 'body']);
        });

        Schema::create('app_settings', function (Blueprint $table) {
            $table->comment('Configurações gerais do sistema (chave/valor). Nunca guarda chaves de API');
            $table->string('setting_key', 120)->primary()->comment('Chave. Ex.: points.max_suggestions_per_day');
            $table->json('value')->comment('Valor tipado pela aplicação');
            $table->string('group', 60)->comment('Agrupamento na tela de configurações');
            $table->foreignId('updated_by_user_id')->nullable()->comment('Último administrador que alterou')->constrained('users')->nullOnDelete();
            $table->dateTime('updated_at')->comment('Data da última alteração (UTC)');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('app_settings');
        Schema::dropIfExists('educational_contents');
        Schema::dropIfExists('content_categories');
        Schema::dropIfExists('admin_activity_logs');
        Schema::dropIfExists('collection_point_reviews');
    }
};
