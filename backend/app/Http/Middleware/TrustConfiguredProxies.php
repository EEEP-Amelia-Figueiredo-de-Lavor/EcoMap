<?php

namespace App\Http\Middleware;

use Illuminate\Http\Middleware\TrustProxies;

/**
 * Só confia nos cabeçalhos X-Forwarded-* vindos dos proxies listados em
 * TRUSTED_PROXIES. Sem a variável, nenhum proxy é confiável e o IP do cliente
 * é o da conexão: assim ninguém forja X-Forwarded-For para escapar do limite
 * de tentativas de login.
 */
class TrustConfiguredProxies extends TrustProxies
{
    protected function proxies()
    {
        $value = trim((string) config('ecomap.trusted_proxies'));

        if ($value === '') {
            return null;
        }
        if ($value === '*' || $value === '**') {
            return $value;
        }

        return array_values(array_filter(array_map('trim', explode(',', $value))));
    }
}
