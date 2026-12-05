<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('waste_categories', function (Blueprint $table) {
            $table->comment('Categorias de resíduos (sem subcategorias)');
            $table->id()->comment('Identificador interno');
            $table->uuid('uuid')->unique()->comment('Identificador público');
            $table->string('name', 120)->comment('Nome da categoria. Ex.: Papel');
            $table->string('slug', 140)->unique()->comment('Identificador legível');
            $table->text('description')->nullable()->comment('Descrição da categoria');
            $table->text('disposal_guidance')->nullable()->comment('Orientação de descarte correto');
            $table->text('health_risk_notes')->nullable()->comment('Riscos à saúde e ao meio ambiente');
            $table->enum('hazard_level', ['none', 'low', 'medium', 'high'])->default('none')->comment('Nível de periculosidade');
            $table->char('color_hex', 7)->comment('Cor da categoria no app (padrão CONAMA 275/2001). Ex.: #0596FF');
            $table->string('icon_key', 60)->comment('Chave do ícone no app');
            $table->boolean('is_active')->default(true)->comment('Categoria visível no app. Desativar, nunca apagar, se houver vínculos');
            $table->unsignedSmallInteger('sort_order')->default(0)->comment('Ordem de exibição');
            $table->dateTime('created_at')->nullable()->comment('Data de criação (UTC)');
            $table->dateTime('updated_at')->nullable()->comment('Data da última alteração (UTC)');
            $table->dateTime('deleted_at')->nullable()->comment('Exclusão lógica');
            $table->index(['is_active', 'sort_order']);
        });

        Schema::create('collection_points', function (Blueprint $table) {
            $table->comment('Pontos de coleta e descarte (cadastrados por administradores ou sugeridos por cidadãos)');
            $table->id()->comment('Identificador interno');
            $table->uuid('uuid')->unique()->comment('Identificador público');
            $table->string('name', 150)->comment('Nome do local');
            $table->text('description')->nullable()->comment('Descrição, inclusive o que o local aceita (tela Tipos aceitos)');
            $table->enum('point_type', ['ecoponto', 'cooperative', 'retail', 'pharmacy', 'health_facility', 'company', 'public_agency', 'other'])
                ->comment('Tipo de estabelecimento');
            $table->enum('status', ['pending', 'active', 'inactive', 'rejected'])->comment('Situação: pendente, ativo, inativo ou recusado');
            $table->string('phone', 20)->nullable()->comment('Telefone do local');
            $table->string('email', 190)->nullable()->comment('E-mail do local');
            $table->string('website', 255)->nullable()->comment('Site do local');
            $table->string('street', 190)->comment('Logradouro');
            $table->string('number', 20)->nullable()->comment('Número');
            $table->string('complement', 120)->nullable()->comment('Complemento');
            $table->string('neighborhood', 120)->nullable()->comment('Bairro');
            $table->string('city', 120)->comment('Cidade');
            $table->char('state', 2)->comment('UF. Ex.: CE');
            $table->char('postal_code', 8)->nullable()->comment('CEP, só dígitos');
            $table->decimal('latitude', 10, 7)->comment('Latitude (graus decimais)');
            $table->decimal('longitude', 10, 7)->comment('Longitude (graus decimais)');
            $table->string('google_place_id', 255)->nullable()->unique()->comment('Identificador opcional do Google, só para evitar duplicidade');
            $table->foreignId('submitted_by_user_id')->nullable()->comment('Cidadão que sugeriu o ponto')->constrained('users')->nullOnDelete();
            $table->foreignId('created_by_user_id')->nullable()->comment('Administrador que cadastrou o ponto diretamente')->constrained('users')->nullOnDelete();
            $table->foreignId('updated_by_user_id')->nullable()->comment('Último administrador que editou')->constrained('users')->nullOnDelete();
            $table->foreignId('reviewed_by_user_id')->nullable()->comment('Último administrador que avaliou')->constrained('users')->nullOnDelete();
            $table->dateTime('reviewed_at')->nullable()->comment('Data da última avaliação (UTC)');
            $table->dateTime('created_at')->nullable()->comment('Data de criação (UTC)');
            $table->dateTime('updated_at')->nullable()->comment('Data da última alteração (UTC)');
            $table->dateTime('deleted_at')->nullable()->comment('Exclusão lógica');
            $table->index(['status', 'point_type']);
            $table->index(['status', 'created_at']);
            $table->index(['state', 'city']);
        });

        // Coluna espacial gerada a partir das coordenadas. Validado no MySQL 8.4:
        // a sintaxe exige "POINT AS (...) STORED SRID 4326". POINT é (longitude, latitude).
        DB::statement(<<<'SQL'
            ALTER TABLE collection_points
                ADD COLUMN location POINT AS (ST_SRID(POINT(longitude, latitude), 4326)) STORED SRID 4326 NOT NULL
                    COMMENT 'Posição geográfica gerada de POINT(longitude, latitude), SRID 4326' AFTER longitude,
                ADD SPATIAL INDEX collection_points_location_spatial (location),
                ADD CONSTRAINT collection_points_latitude_check CHECK (latitude BETWEEN -90 AND 90),
                ADD CONSTRAINT collection_points_longitude_check CHECK (longitude BETWEEN -180 AND 180)
        SQL);

        Schema::create('collection_point_schedules', function (Blueprint $table) {
            $table->comment('Horários de funcionamento: uma linha por intervalo (turno duplo = duas linhas no dia)');
            $table->id()->comment('Identificador interno');
            $table->foreignId('collection_point_id')->comment('Ponto de coleta')->constrained('collection_points')->cascadeOnDelete();
            $table->unsignedTinyInteger('weekday')->comment('Dia da semana: 0 = domingo … 6 = sábado');
            $table->time('opens_at')->comment('Início do intervalo');
            $table->time('closes_at')->comment('Fim do intervalo');
            $table->dateTime('created_at')->nullable()->comment('Data de criação (UTC)');
            $table->dateTime('updated_at')->nullable()->comment('Data da última alteração (UTC)');
            $table->unique(['collection_point_id', 'weekday', 'opens_at'], 'cp_schedules_point_weekday_opens_unique');
            $table->index(['collection_point_id', 'weekday'], 'cp_schedules_point_weekday_index');
        });

        DB::statement(<<<'SQL'
            ALTER TABLE collection_point_schedules
                ADD CONSTRAINT collection_point_schedules_weekday_check CHECK (weekday BETWEEN 0 AND 6),
                ADD CONSTRAINT collection_point_schedules_interval_check CHECK (closes_at > opens_at)
        SQL);

        Schema::create('collection_point_waste_categories', function (Blueprint $table) {
            $table->comment('Categorias aceitas por ponto de coleta (N:N)');
            $table->foreignId('collection_point_id')->comment('Ponto de coleta')->constrained('collection_points')->cascadeOnDelete();
            $table->foreignId('waste_category_id')->comment('Categoria aceita')->constrained('waste_categories')->restrictOnDelete();
            $table->string('conditions', 255)->nullable()->comment('Restrição do ponto. Ex.: somente tampinhas');
            $table->dateTime('created_at')->useCurrent()->comment('Data do vínculo (UTC)');
            $table->primary(['collection_point_id', 'waste_category_id']);
            $table->index('waste_category_id');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('collection_point_waste_categories');
        Schema::dropIfExists('collection_point_schedules');
        Schema::dropIfExists('collection_points');
        Schema::dropIfExists('waste_categories');
    }
};
