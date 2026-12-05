<?php

namespace App\Enums;

enum PointType: string
{
    case Ecoponto = 'ecoponto';
    case Cooperative = 'cooperative';
    case Retail = 'retail';
    case Pharmacy = 'pharmacy';
    case HealthFacility = 'health_facility';
    case Company = 'company';
    case PublicAgency = 'public_agency';
    case Other = 'other';

    public function label(): string
    {
        return match ($this) {
            self::Ecoponto => 'Ecoponto',
            self::Cooperative => 'Cooperativa de reciclagem',
            self::Retail => 'Comércio',
            self::Pharmacy => 'Farmácia',
            self::HealthFacility => 'Unidade de saúde',
            self::Company => 'Empresa',
            self::PublicAgency => 'Órgão público',
            self::Other => 'Outro',
        };
    }
}
