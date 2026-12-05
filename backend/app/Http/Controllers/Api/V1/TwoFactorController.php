<?php

namespace App\Http\Controllers\Api\V1;

use App\Exceptions\BusinessRuleException;
use App\Http\Controllers\Controller;
use App\Http\Requests\Auth\CodeRequest;
use App\Http\Requests\Me\PasswordRequest;
use App\Services\AdminActivityLogger;
use App\Services\Auth\TwoFactorService;
use App\Services\PasswordConfirmationService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;

class TwoFactorController extends Controller
{
    public function __construct(
        private readonly TwoFactorService $twoFactor,
        private readonly AdminActivityLogger $audit,
    ) {}

    public function store(Request $request): JsonResponse
    {
        return response()->json($this->twoFactor->start($request->user()));
    }

    public function confirm(CodeRequest $request): JsonResponse
    {
        $user = $request->user();
        $codes = $this->twoFactor->confirm($user, $request->string('code'));
        if ($user->isAdmin()) {
            $this->audit->log($user, 'auth.two_factor_enabled', $user);
        }

        return response()->json([
            'message' => 'Verificação em duas etapas ativada. Guarde seus códigos de recuperação.',
            'recovery_codes' => $codes,
        ]);
    }

    /** Só cidadãos podem desligar o 2FA (obrigatório para administradores). */
    public function destroy(PasswordRequest $request): JsonResponse
    {
        $user = $request->user();
        if ($user->isAdmin()) {
            throw new BusinessRuleException('A verificação em duas etapas é obrigatória para administradores.', 'two_factor_required_for_admins', 403);
        }
        if (! Hash::check($request->string('password'), $user->password)) {
            throw new BusinessRuleException('Senha incorreta.', 'invalid_password', 422, ['errors' => ['password' => ['Senha incorreta.']]]);
        }

        $this->twoFactor->disable($user);

        return response()->json(['message' => 'Verificação em duas etapas desativada.']);
    }

    public function recoveryCodes(Request $request, PasswordConfirmationService $confirmation): JsonResponse
    {
        $user = $request->user();
        $confirmation->ensureRecentlyConfirmed($user);
        $codes = $this->twoFactor->regenerateRecoveryCodes($user);
        if ($user->isAdmin()) {
            $this->audit->log($user, 'auth.recovery_codes_regenerated', $user);
        }

        return response()->json(['message' => 'Novos códigos gerados. Os anteriores não valem mais.', 'recovery_codes' => $codes]);
    }
}
