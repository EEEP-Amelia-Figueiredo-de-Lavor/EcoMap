<?php

namespace App\Services\Auth;

use App\Models\User;
use Illuminate\Support\Str;

/** Tokens Sanctum, um por aparelho, com expiração conforme o tipo de usuário. */
class TokenService
{
    public function issue(User $user, string $deviceName): string
    {
        $minutes = $user->isAdmin()
            ? config('ecomap.tokens.admin_ttl_minutes')
            : config('ecomap.tokens.citizen_ttl_minutes');

        $token = $user->createToken(Str::limit(trim($deviceName), 120, ''), ['*'], now()->addMinutes($minutes));
        $token->accessToken->forceFill(['last_used_at' => now()])->save();

        $user->forceFill(['last_login_at' => now()])->save();

        return $token->plainTextToken;
    }

    public function revokeAll(User $user, ?int $exceptTokenId = null): void
    {
        $user->tokens()
            ->when($exceptTokenId, fn ($q) => $q->where('id', '!=', $exceptTokenId))
            ->delete();
    }
}
