<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/** Usuário suspenso recebe 403 em qualquer rota autenticada. */
class EnsureUserIsActive
{
    public function handle(Request $request, Closure $next): Response
    {
        $user = $request->user();

        if ($user && ! $user->isActive()) {
            return response()->json([
                'message' => 'Sua conta está suspensa. Fale com a equipe do EcoMap.',
                'code' => 'account_suspended',
            ], 403);
        }

        return $next($request);
    }
}
