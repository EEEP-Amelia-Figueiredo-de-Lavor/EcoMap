<?php

namespace App\Services;

use Illuminate\Database\Eloquent\Builder;

/**
 * Consultas por localização com bindings (nunca valores concatenados).
 * Usa só as colunas latitude/longitude e funções que existem tanto no MariaDB
 * quanto no MySQL 8. POINT é sempre (longitude, latitude).
 */
final class GeoQuery
{
    /** Filtro por bounding box (usa o índice de latitude/longitude). */
    public static function withinBox(Builder $query, float $south, float $west, float $north, float $east): Builder
    {
        return $query
            ->whereBetween('collection_points.latitude', [$south, $north])
            ->whereBetween('collection_points.longitude', [$west, $east]);
    }

    /** Bounding box aproximada de um raio em metros ao redor de um ponto. */
    public static function boxAround(float $lat, float $lng, int $radiusM): array
    {
        $dLat = $radiusM / 111320;
        $dLng = $radiusM / (111320 * max(0.01, cos(deg2rad($lat))));

        return [
            max(-90, $lat - $dLat), max(-180, $lng - $dLng),
            min(90, $lat + $dLat), min(180, $lng + $dLng),
        ];
    }

    public static function distanceExpression(): string
    {
        return 'ST_Distance_Sphere(POINT(collection_points.longitude, collection_points.latitude), POINT(?, ?))';
    }

    /** Filtra por raio real (metros) e seleciona a distância como distance_m. */
    public static function withinRadius(Builder $query, float $lat, float $lng, int $radiusM): Builder
    {
        [$s, $w, $n, $e] = self::boxAround($lat, $lng, $radiusM);
        self::withinBox($query, $s, $w, $n, $e);

        return $query->whereRaw(self::distanceExpression().' <= ?', [$lng, $lat, $radiusM]);
    }

    public static function selectDistance(Builder $query, float $lat, float $lng): Builder
    {
        return $query->selectRaw(self::distanceExpression().' AS distance_m', [$lng, $lat]);
    }

    public static function orderByDistance(Builder $query, float $lat, float $lng): Builder
    {
        return $query->orderByRaw(self::distanceExpression(), [$lng, $lat]);
    }
}
