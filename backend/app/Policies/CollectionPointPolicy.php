<?php

namespace App\Policies;

use App\Models\CollectionPoint;
use App\Models\User;

class CollectionPointPolicy
{
    /** "Minhas sugestões": só quem sugeriu vê a própria sugestão. */
    public function viewSuggestion(User $user, CollectionPoint $point): bool
    {
        return $point->submitted_by_user_id !== null && $point->submitted_by_user_id === $user->id;
    }
}
