<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('cache', function (Blueprint $table) {
            $table->comment('Tabela técnica do Laravel: cache (limites de tentativas, desafios de login)');
            $table->string('key')->primary()->comment('Chave do item');
            $table->mediumText('value')->comment('Valor serializado');
            $table->bigInteger('expiration')->index()->comment('Expiração (timestamp Unix)');
        });

        Schema::create('cache_locks', function (Blueprint $table) {
            $table->comment('Tabela técnica do Laravel: travas atômicas do cache');
            $table->string('key')->primary()->comment('Chave da trava');
            $table->string('owner')->comment('Dono da trava');
            $table->bigInteger('expiration')->index()->comment('Expiração (timestamp Unix)');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('cache');
        Schema::dropIfExists('cache_locks');
    }
};
