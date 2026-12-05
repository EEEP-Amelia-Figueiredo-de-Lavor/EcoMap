<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/**
 * Rotas /admin: exige perfil administrativo, senha já trocada e 2FA
 * confirmado. A sessão curta (8 h / 30 min sem uso) é verificada na
 * autenticação do token (AppServiceProvider).
 */
class EnsureAdminAccess
{
    public function handle(Request $request, Closure $next): Response
    {
        $user = $request->user();

        if (! $user?->isAdmin()) {
            return $this->deny('Você não tem permissão para esta ação.', 'forbidden');
        }
        if ($user->must_change_password) {
            return $this->deny('Defina uma nova senha para continuar.', 'password_change_required');
        }
        if (! $user->hasTwoFactorEnabled()) {
            return $this->deny('Configure a verificação em duas etapas para acessar a área administrativa.', 'two_factor_setup_required');
        }

        return $next($request);
    }

    private function deny(string $message, string $code): Response
    {
        return response()->json(['message' => $message, 'code' => $code], 403);
    }
}
