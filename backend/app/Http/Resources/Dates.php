<?php

namespace App\Http\Resources;

use DateTimeInterface;

/** Datas em ISO 8601 (UTC). O app converte para America/Sao_Paulo na exibição. */
final class Dates
{
    public static function iso(?DateTimeInterface $date): ?string
    {
        return $date?->format('Y-m-d\TH:i:s\Z');
    }
}
