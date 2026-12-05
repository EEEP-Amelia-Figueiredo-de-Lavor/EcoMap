<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\DeviceResource;
use App\Models\PersonalAccessToken;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

class DeviceController extends Controller
{
    public function index(Request $request): AnonymousResourceCollection
    {
        return DeviceResource::collection(
            $request->user()->tokens()->orderByDesc('last_used_at')->get(),
        );
    }

    public function destroy(Request $request, string $uuid): JsonResponse
    {
        $token = PersonalAccessToken::query()->where('uuid', $uuid)->firstOrFail();
        $this->authorize('delete', $token);
        $token->delete();

        return response()->json(['message' => 'Aparelho desconectado.']);
    }

    public function destroyOthers(Request $request): JsonResponse
    {
        $current = $request->user()->currentAccessToken();
        $count = $request->user()->tokens()->where('id', '!=', $current->id)->delete();

        return response()->json(['message' => 'Os outros aparelhos foram desconectados.', 'disconnected' => $count]);
    }
}
