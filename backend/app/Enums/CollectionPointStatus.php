<?php

namespace App\Enums;

enum CollectionPointStatus: string
{
    case Pending = 'pending';
    case Active = 'active';
    case Inactive = 'inactive';
    case Rejected = 'rejected';

    /**
     * Máquina de estados: pending → active | rejected; active ↔ inactive; rejected é final.
     *
     * @return list<self>
     */
    public function allowedTransitions(): array
    {
        return match ($this) {
            self::Pending => [self::Active, self::Rejected],
            self::Active => [self::Inactive],
            self::Inactive => [self::Active],
            self::Rejected => [],
        };
    }

    public function canTransitionTo(self $target): bool
    {
        return in_array($target, $this->allowedTransitions(), true);
    }

    public function label(): string
    {
        return match ($this) {
            self::Pending => 'Em avaliação',
            self::Active => 'Ativo',
            self::Inactive => 'Inativo',
            self::Rejected => 'Recusado',
        };
    }
}
