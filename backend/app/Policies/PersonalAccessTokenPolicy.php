<?php

namespace App\Policies;

use App\Models\PersonalAccessToken;
use App\Models\User;

class PersonalAccessTokenPolicy
{
    /** O usuário só encerra os próprios aparelhos. */
    public function delete(User $user, PersonalAccessToken $token): bool
    {
        return $token->tokenable_type === $user->getMorphClass() && (int) $token->tokenable_id === $user->id;
    }
}
