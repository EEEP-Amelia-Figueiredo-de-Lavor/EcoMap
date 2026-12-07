<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/** Nova finalidade de código: desbloquear a conta pelo e-mail. */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('verification_codes', function (Blueprint $table) {
            $table->enum('purpose', ['email_verification', 'password_reset', 'account_unlock'])
                ->comment('Finalidade do código')->change();
        });
    }

    public function down(): void
    {
        DB::table('verification_codes')->where('purpose', 'account_unlock')->delete();

        Schema::table('verification_codes', function (Blueprint $table) {
            $table->enum('purpose', ['email_verification', 'password_reset'])
                ->comment('Finalidade do código')->change();
        });
    }
};
