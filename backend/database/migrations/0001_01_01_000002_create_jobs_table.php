<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('jobs', function (Blueprint $table) {
            $table->comment('Tabela técnica do Laravel: fila de tarefas (envio de e-mails)');
            $table->id()->comment('Identificador interno');
            $table->string('queue')->index()->comment('Nome da fila');
            $table->longText('payload')->comment('Tarefa serializada');
            $table->unsignedSmallInteger('attempts')->comment('Tentativas de execução');
            $table->unsignedInteger('reserved_at')->nullable()->comment('Reserva pelo worker (timestamp Unix)');
            $table->unsignedInteger('available_at')->comment('Disponível a partir de (timestamp Unix)');
            $table->unsignedInteger('created_at')->comment('Criação (timestamp Unix)');
        });

        Schema::create('job_batches', function (Blueprint $table) {
            $table->comment('Tabela técnica do Laravel: lotes de tarefas');
            $table->string('id')->primary()->comment('Identificador do lote');
            $table->string('name')->comment('Nome do lote');
            $table->integer('total_jobs')->comment('Total de tarefas');
            $table->integer('pending_jobs')->comment('Tarefas pendentes');
            $table->integer('failed_jobs')->comment('Tarefas com falha');
            $table->longText('failed_job_ids')->comment('Identificadores das tarefas com falha');
            $table->mediumText('options')->nullable()->comment('Opções do lote');
            $table->integer('cancelled_at')->nullable()->comment('Cancelamento (timestamp Unix)');
            $table->integer('created_at')->comment('Criação (timestamp Unix)');
            $table->integer('finished_at')->nullable()->comment('Conclusão (timestamp Unix)');
        });

        Schema::create('failed_jobs', function (Blueprint $table) {
            $table->comment('Tabela técnica do Laravel: tarefas que falharam');
            $table->id()->comment('Identificador interno');
            $table->string('uuid')->unique()->comment('Identificador da tarefa');
            $table->string('connection')->comment('Conexão da fila');
            $table->string('queue')->comment('Nome da fila');
            $table->longText('payload')->comment('Tarefa serializada');
            $table->longText('exception')->comment('Erro registrado');
            $table->dateTime('failed_at')->useCurrent()->comment('Data da falha (UTC)');
            $table->index(['connection', 'queue', 'failed_at']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('jobs');
        Schema::dropIfExists('job_batches');
        Schema::dropIfExists('failed_jobs');
    }
};
