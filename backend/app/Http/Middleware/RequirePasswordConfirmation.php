<?php

namespace App\Http\Middleware;

use App\Services\PasswordConfirmationService;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/** Ações sensíveis: senha confirmada nos últimos 10 minutos (POST me/confirm-password). */
class RequirePasswordConfirmation
{
    public function __construct(private readonly PasswordConfirmationService $confirmation) {}

    public function handle(Request $request, Closure $next): Response
    {
        if (! $this->confirmation->isRecentlyConfirmed($request->user())) {
            return response()->json([
                'message' => 'Confirme sua senha para continuar.',
                'code' => 'password_confirmation_required',
            ], 423);
        }

        return $next($request);
    }
}
