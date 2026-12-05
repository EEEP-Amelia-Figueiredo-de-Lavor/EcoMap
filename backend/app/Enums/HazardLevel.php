<?php

namespace App\Enums;

enum HazardLevel: string
{
    case None = 'none';
    case Low = 'low';
    case Medium = 'medium';
    case High = 'high';

    public function label(): string
    {
        return match ($this) {
            self::None => 'Nenhum',
            self::Low => 'Baixo',
            self::Medium => 'Médio',
            self::High => 'Alto',
        };
    }
}
