<?php

namespace App\Http\Controllers\Api\V1;

use App\Enums\VerificationPurpose;
use App\Http\Controllers\Controller;
use App\Http\Requests\Auth\CodeRequest;
use App\Http\Requests\Auth\ForgotPasswordRequest;
use App\Http\Requests\Auth\LoginRequest;
use App\Http\Requests\Auth\RegisterRequest;
use App\Http\Requests\Auth\ResetPasswordRequest;
use App\Http\Requests\Auth\TwoFactorChallengeRequest;
use App\Http\Requests\Auth\UnlockAccountRequest;
use App\Http\Resources\MeResource;
use App\Services\AccountService;
use App\Services\AdminActivityLogger;
use App\Services\Auth\AuthService;
use App\Services\VerificationCodeService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class AuthController extends Controller
{
    public function __construct(
        private readonly AuthService $auth,
        private readonly AccountService $account,
        private readonly VerificationCodeService $codes,
    ) {}

    public function register(RegisterRequest $request): JsonResponse
    {
        $result = $this->auth->register($request->validated(), $request->ip());

        return response()->json([
            'message' => 'Conta criada. Enviamos um código de 6 dígitos para o seu e-mail.',
            'token' => $result['token'],
            'user' => new MeResource($result['user']->fresh()),
        ], 201);
    }

    public function login(LoginRequest $request): JsonResponse
    {
        $result = $this->auth->login(
            $request->string('identifier'), $request->string('password'), $request->string('device_name'),
            $request->ip(), $request->userAgent(),
        );

        return response()->json($this->loginPayload($result));
    }

    public function twoFactorChallenge(TwoFactorChallengeRequest $request): JsonResponse
    {
        $result = $this->auth->twoFactorChallenge(
            $request->string('challenge'), $request->input('code'), $request->input('recovery_code'),
            $request->ip(), $request->userAgent(),
        );

        return response()->json($this->loginPayload($result));
    }

    public function logout(Request $request, AdminActivityLogger $audit): JsonResponse
    {
        $user = $request->user();
        $user->currentAccessToken()?->delete();
        if ($user->isAdmin()) {
            $audit->log($user, 'auth.logout', $user);
        }

        return response()->json(['message' => 'Você saiu da sua conta.']);
    }

    public function verifyEmail(CodeRequest $request): JsonResponse
    {
        $this->account->verifyEmail($request->user(), $request->string('code'));

        return response()->json(['message' => 'E-mail confirmado.', 'user' => new MeResource($request->user()->fresh())]);
    }

    public function resendEmail(Request $request): JsonResponse
    {
        $user = $request->user();
        if ($user->hasVerifiedEmail()) {
            return response()->json(['message' => 'Seu e-mail já está confirmado.']);
        }
        $this->codes->send($user, VerificationPurpose::EmailVerification);

        return response()->json(['message' => 'Enviamos um novo código para o seu e-mail.', 'retry_after' => 60]);
    }

    public function requestUnlock(ForgotPasswordRequest $request): JsonResponse
    {
        $this->account->requestAccountUnlock($this->auth->findByIdentifier($request->string('identifier')));

        return response()->json([
            'message' => 'Se a conta existir e estiver bloqueada, enviamos um código para o e-mail cadastrado.',
        ]);
    }

    public function unlock(UnlockAccountRequest $request): JsonResponse
    {
        $identifier = (string) $request->string('identifier');
        $attempts = $this->account->unlockAccount(
            $this->auth->findByIdentifier($identifier), (string) $request->string('code'), $identifier, (string) $request->ip(),
        );

        return response()->json([
            'message' => 'Conta desbloqueada. Você já pode entrar.',
            'attempts' => $attempts,
        ]);
    }

    public function forgotPassword(ForgotPasswordRequest $request): JsonResponse
    {
        $this->account->requestPasswordReset($this->auth->findByIdentifier($request->string('identifier')));

        return response()->json([
            'message' => 'Se existir uma conta com esses dados, enviamos um código para o e-mail cadastrado.',
        ]);
    }

    public function resetPassword(ResetPasswordRequest $request): JsonResponse
    {
        $this->account->resetPassword(
            $this->auth->findByIdentifier($request->string('identifier')),
            $request->string('code'),
            $request->string('password'),
        );

        return response()->json(['message' => 'Senha alterada. Entre com a nova senha.']);
    }

    /** @param array<string, mixed> $result */
    private function loginPayload(array $result): array
    {
        if ($result['two_factor_required']) {
            return [
                'two_factor_required' => true,
                'challenge' => $result['challenge'],
                'expires_in' => $result['expires_in'],
            ];
        }

        return [
            'two_factor_required' => false,
            'token' => $result['token'],
            'user' => new MeResource($result['user']),
        ];
    }
}
