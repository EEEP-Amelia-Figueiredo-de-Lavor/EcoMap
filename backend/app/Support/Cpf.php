<?php

namespace App\Support;

use RuntimeException;

/**
 * CPF: validação pelos dígitos verificadores, normalização, HMAC e máscara.
 * O CPF nunca vai para logs, auditoria ou respostas da API sem máscara.
 */
final class Cpf
{
    public static function normalize(?string $value): string
    {
        return preg_replace('/\D/', '', (string) $value) ?? '';
    }

    public static function isValid(?string $value): bool
    {
        $cpf = self::normalize($value);

        if (strlen($cpf) !== 11 || preg_match('/^(\d)\1{10}$/', $cpf)) {
            return false;
        }

        for ($t = 9; $t < 11; $t++) {
            $sum = 0;
            for ($i = 0; $i < $t; $i++) {
                $sum += (int) $cpf[$i] * (($t + 1) - $i);
            }
            $digit = ((10 * $sum) % 11) % 10;
            if ((int) $cpf[$t] !== $digit) {
                return false;
            }
        }

        return true;
    }

    /** Indica se o identificador do login tem formato de CPF (11 dígitos, com ou sem máscara). */
    public static function looksLikeCpf(string $identifier): bool
    {
        return (bool) preg_match('/^\d{3}\.?\d{3}\.?\d{3}-?\d{2}$/', trim($identifier));
    }

    public static function hash(string $value): string
    {
        $key = config('ecomap.cpf_hash_key');
        if (! is_string($key) || $key === '') {
            throw new RuntimeException('CPF_HASH_KEY não configurada.');
        }

        return hash_hmac('sha256', self::normalize($value), $key);
    }

    /** Máscara exibida no app e na área administrativa: ***.456.789-** */
    public static function mask(?string $value): ?string
    {
        $cpf = self::normalize($value);
        if (strlen($cpf) !== 11) {
            return null;
        }

        return '***.'.substr($cpf, 3, 3).'.'.substr($cpf, 6, 3).'-**';
    }
}
