<?php

use App\Http\Middleware\CorrelationId;
use App\Http\Middleware\EnsureAdminAccess;
use App\Http\Middleware\EnsurePasswordChanged;
use App\Http\Middleware\EnsureUserIsActive;
use App\Http\Middleware\ForceJsonResponse;
use App\Http\Middleware\RequirePasswordConfirmation;
use App\Http\Middleware\SecurityHeaders;
use App\Http\Middleware\TrustConfiguredProxies;
use Illuminate\Auth\Access\AuthorizationException;
use Illuminate\Auth\AuthenticationException;
use Illuminate\Database\Eloquent\ModelNotFoundException;
use Illuminate\Foundation\Application;
use Illuminate\Foundation\Configuration\Exceptions;
use Illuminate\Foundation\Configuration\Middleware;
use Illuminate\Http\Exceptions\ThrottleRequestsException;
use Illuminate\Http\Middleware\HandleCors;
use Illuminate\Http\Middleware\TrustProxies;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Context;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpKernel\Exception\AccessDeniedHttpException;
use Symfony\Component\HttpKernel\Exception\HttpExceptionInterface;
use Symfony\Component\HttpKernel\Exception\MethodNotAllowedHttpException;
use Symfony\Component\HttpKernel\Exception\NotFoundHttpException;

// Erros não guardam os valores dos parâmetros na pilha de chamadas: senhas,
// códigos e CPFs passados para funções nunca vão parar no log. Vale mesmo se
// o php.ini do servidor estiver com o valor de desenvolvimento.
ini_set('zend.exception_ignore_args', '1');

return Application::configure(basePath: dirname(__DIR__))
    ->withRouting(
        web: __DIR__.'/../routes/web.php',
        api: __DIR__.'/../routes/api.php',
        apiPrefix: 'api/v1',
        commands: __DIR__.'/../routes/console.php',
        health: '/up',
    )
    ->withMiddleware(function (Middleware $middleware): void {
        // Sem cliente web: a API não habilita CORS.
        $middleware->remove(HandleCors::class);
        $middleware->prepend(CorrelationId::class);
        $middleware->append(SecurityHeaders::class);
        $middleware->api(prepend: [ForceJsonResponse::class]);
        // Proxies confiáveis vêm de TRUSTED_PROXIES (config/ecomap.php); sem ela, nenhum.
        $middleware->replace(TrustProxies::class, TrustConfiguredProxies::class);

        $middleware->alias([
            'active' => EnsureUserIsActive::class,
            'password.changed' => EnsurePasswordChanged::class,
            'admin' => EnsureAdminAccess::class,
            'password.confirmed' => RequirePasswordConfirmation::class,
        ]);

        // API sem telas: usuário não autenticado não é redirecionado.
        $middleware->redirectGuestsTo(fn () => null);
    })
    ->withExceptions(function (Exceptions $exceptions): void {
        $exceptions->shouldRenderJsonWhen(
            fn (Request $request) => $request->is('api/*') || $request->expectsJson(),
        );

        // Formato único de erro: message, errors por campo (validação) e código HTTP correto.
        $exceptions->render(function (ValidationException $e, Request $request) {
            if (! $request->is('api/*')) {
                return null;
            }

            return response()->json([
                'message' => collect($e->errors())->flatten()->first() ?? 'Confira os dados informados.',
                'code' => 'validation_failed',
                'errors' => $e->errors(),
            ], $e->status);
        });

        $exceptions->render(function (AuthenticationException $e, Request $request) {
            return response()->json(['message' => 'Sua sessão expirou. Entre de novo.', 'code' => 'unauthenticated'], 401);
        });

        $exceptions->render(function (AuthorizationException|AccessDeniedHttpException $e, Request $request) {
            if (! $request->is('api/*')) {
                return null;
            }

            return response()->json(['message' => 'Você não tem permissão para esta ação.', 'code' => 'forbidden'], 403);
        });

        $exceptions->render(function (ModelNotFoundException|NotFoundHttpException $e, Request $request) {
            if (! $request->is('api/*')) {
                return null;
            }

            return response()->json(['message' => 'Não encontrado.', 'code' => 'not_found'], 404);
        });

        $exceptions->render(function (MethodNotAllowedHttpException $e, Request $request) {
            return response()->json(['message' => 'Método não permitido.', 'code' => 'method_not_allowed'], 405);
        });

        $exceptions->render(function (ThrottleRequestsException $e, Request $request) {
            $retry = (int) ($e->getHeaders()['Retry-After'] ?? 60);

            return response()->json([
                'message' => 'Muitas tentativas. Tente de novo em instantes.',
                'code' => 'too_many_requests',
                'retry_after' => $retry,
            ], 429, $e->getHeaders());
        });

        // Erros inesperados: mensagem genérica + identificador de correlação; detalhes só no log.
        $exceptions->render(function (Throwable $e, Request $request) {
            if (! $request->is('api/*') || $e instanceof HttpExceptionInterface || config('app.debug')) {
                return null;
            }

            return response()->json([
                'message' => 'Algo deu errado do nosso lado. Tente de novo em instantes.',
                'code' => 'server_error',
                'correlation_id' => Context::get('correlation_id'),
            ], 500);
        });
    })->create();
