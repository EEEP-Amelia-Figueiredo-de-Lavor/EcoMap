<?php

namespace App\Services;

use Illuminate\Database\Eloquent\Builder;

/**
 * Consultas espaciais com bindings (nunca valores concatenados).
 * POINT é sempre (longitude, latitude); o polígono usa axis-order=long-lat.
 */
final class GeoQuery
{
    /** Filtro por bounding box com MBRContains (usa o SPATIAL INDEX). */
    public static function withinBox(Builder $query, float $south, float $west, float $north, float $east): Builder
    {
        $wkt = sprintf(
            'POLYGON((%1$.7F %2$.7F, %3$.7F %2$.7F, %3$.7F %4$.7F, %1$.7F %4$.7F, %1$.7F %2$.7F))',
            $west, $south, $east, $north,
        );

        return $query->whereRaw(
            "MBRContains(ST_GeomFromText(?, 4326, 'axis-order=long-lat'), collection_points.location)",
            [$wkt],
        );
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
        return 'ST_Distance_Sphere(collection_points.location, ST_SRID(POINT(?, ?), 4326))';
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
