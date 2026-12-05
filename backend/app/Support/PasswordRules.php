<?php

namespace App\Support;

use Illuminate\Validation\Rules\Password;

/**
 * Regras de senha: cidadãos com 8+ caracteres; administradores com 12+.
 * Sempre letras, números e verificação contra senhas vazadas.
 */
final class PasswordRules
{
    public static function citizen(): Password
    {
        return Password::min(8)->letters()->numbers()->uncompromised();
    }

    public static function admin(): Password
    {
        return Password::min(12)->letters()->numbers()->uncompromised();
    }

    public static function for(bool $isAdmin): Password
    {
        return $isAdmin ? self::admin() : self::citizen();
    }
}
