<?php

namespace App\Enums;

enum RejectionReason: string
{
    case Duplicate = 'duplicate';
    case NotFound = 'not_found';
    case WrongCategories = 'wrong_categories';
    case InsufficientInfo = 'insufficient_info';
    case Other = 'other';

    public function label(): string
    {
        return match ($this) {
            self::Duplicate => 'Local duplicado',
            self::NotFound => 'Local não encontrado',
            self::WrongCategories => 'Não aceita os resíduos informados',
            self::InsufficientInfo => 'Informações insuficientes',
            self::Other => 'Outro',
        };
    }

    /** Explicação sugerida ao cidadão (editável pelo administrador). */
    public function defaultComment(): string
    {
        return match ($this) {
            self::Duplicate => 'Este local já está no mapa.',
            self::NotFound => 'Não encontramos este local no endereço informado.',
            self::WrongCategories => 'Este local não aceita os resíduos informados.',
            self::InsufficientInfo => 'As informações enviadas não foram suficientes para confirmar o local.',
            self::Other => '',
        };
    }
}
