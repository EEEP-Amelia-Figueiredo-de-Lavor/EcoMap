<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/**
 * Com must_change_password ativo, o usuário só consulta o próprio perfil,
 * troca a senha e sai.
 */
class EnsurePasswordChanged
{
    public function handle(Request $request, Closure $next): Response
    {
        if ($request->user()?->must_change_password) {
            return response()->json([
                'message' => 'Defina uma nova senha para continuar.',
                'code' => 'password_change_required',
            ], 403);
        }

        return $next($request);
    }
}
