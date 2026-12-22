<?php

namespace App\Services;

class GeofenceService
{
    private const EARTH_RADIUS_METERS = 6371000;

    /**
     * Distance en mètres entre deux points GPS (formule de Haversine).
     */
    public function distanceInMeters(
        float $fromLatitude,
        float $fromLongitude,
        float $toLatitude,
        float $toLongitude,
    ): float {
        $latitudeDelta = deg2rad($toLatitude - $fromLatitude);
        $longitudeDelta = deg2rad($toLongitude - $fromLongitude);

        $a = sin($latitudeDelta / 2) ** 2
            + cos(deg2rad($fromLatitude)) * cos(deg2rad($toLatitude))
            * sin($longitudeDelta / 2) ** 2;

        return 2 * self::EARTH_RADIUS_METERS * asin(min(1, sqrt($a)));
    }

    public function isWithinRadius(
        float $latitude,
        float $longitude,
        float $centerLatitude,
        float $centerLongitude,
        int $radiusMeters,
    ): bool {
        return $this->distanceInMeters($latitude, $longitude, $centerLatitude, $centerLongitude)
            <= $radiusMeters;
    }
}
