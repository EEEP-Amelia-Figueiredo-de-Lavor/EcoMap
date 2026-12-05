<?php

namespace App\Http\Controllers\Api\V1;

use App\Enums\ConsentType;
use App\Http\Controllers\Controller;
use App\Http\Requests\Me\ChangePasswordRequest;
use App\Http\Requests\Me\PasswordRequest;
use App\Http\Requests\Me\UpdateConsentRequest;
use App\Http\Requests\Me\UpdateProfileRequest;
use App\Http\Resources\ConsentResource;
use App\Http\Resources\MeResource;
use App\Services\AccountService;
use App\Services\PasswordConfirmationService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class MeController extends Controller
{
    public function __construct(private readonly AccountService $account) {}

    public function show(Request $request): MeResource
    {
        return new MeResource($request->user());
    }

    public function update(UpdateProfileRequest $request): JsonResponse
    {
        $user = $this->account->updateProfile($request->user(), $request->validated());

        return response()->json([
            'message' => $user->hasVerifiedEmail() ? 'Dados atualizados.' : 'Dados atualizados. Enviamos um código para confirmar o novo e-mail.',
            'user' => new MeResource($user->fresh()),
        ]);
    }

    public function password(ChangePasswordRequest $request): JsonResponse
    {
        $this->account->changePassword($request->user(), $request->string('current_password'), $request->string('password'));

        return response()->json(['message' => 'Senha alterada. Os outros aparelhos foram desconectados.', 'user' => new MeResource($request->user()->fresh())]);
    }

    public function destroy(PasswordRequest $request): JsonResponse
    {
        $this->account->deleteAccount($request->user(), $request->string('password'));

        return response()->json(['message' => 'Sua conta foi excluída.']);
    }

    public function confirmPassword(PasswordRequest $request, PasswordConfirmationService $confirmation): JsonResponse
    {
        $confirmation->confirm($request->user(), $request->string('password'));

        return response()->json([
            'message' => 'Senha confirmada.',
            'valid_for_seconds' => config('ecomap.auth.password_confirmation_minutes') * 60,
        ]);
    }

    public function consents(Request $request): JsonResponse
    {
        return response()->json(['data' => ConsentResource::collection($this->account->consents($request->user()))]);
    }

    public function updateConsent(UpdateConsentRequest $request, string $type): JsonResponse
    {
        $consent = ConsentType::tryFrom($type);
        abort_if($consent === null, 404);

        $this->account->setConsent($request->user(), $consent, $request->boolean('granted'), $request->ip());

        return response()->json([
            'message' => $request->boolean('granted') ? 'Consentimento registrado.' : 'Consentimento revogado.',
            'data' => ConsentResource::collection($this->account->consents($request->user())),
        ]);
    }
}
