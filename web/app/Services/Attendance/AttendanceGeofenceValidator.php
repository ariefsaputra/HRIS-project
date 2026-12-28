<?php

namespace App\Services\Attendance;

use App\Models\AttendancePolicy;
use App\Models\WorkLocation;

class AttendanceGeofenceValidator
{
    /**
     * @return array{distance_meters: float, result: 'inside'|'outside'}
     */
    public function validate(
        WorkLocation $location,
        AttendancePolicy $policy,
        float $latitude,
        float $longitude,
        float $accuracyMeters,
        ?string $outsideReason = null,
    ): array {
        if (! $location->hasUsableGeofence()) {
            throw new AttendanceCommandException(
                'LOCATION_NOT_CONFIGURED',
                422,
                'The scheduled work location is not configured for attendance.',
            );
        }

        if (! is_finite($latitude) || ! is_finite($longitude)
            || $latitude < -90 || $latitude > 90
            || $longitude < -180 || $longitude > 180) {
            throw new AttendanceCommandException(
                'INVALID_COORDINATES',
                422,
                'The submitted coordinates are invalid.',
            );
        }

        if (! is_finite($accuracyMeters) || $accuracyMeters <= 0
            || $accuracyMeters > (float) $policy->max_gps_accuracy_meters) {
            throw new AttendanceCommandException(
                'GPS_ACCURACY_TOO_LOW',
                422,
                'The reported location accuracy does not meet the attendance policy.',
            );
        }

        $distance = $this->distanceMeters(
            $latitude,
            $longitude,
            (float) $location->latitude,
            (float) $location->longitude,
        );
        $outside = $distance > (int) $location->geofence_radius_meters;
        if ($outside && ($outsideReason === null || trim($outsideReason) === '')) {
            throw new AttendanceCommandException(
                'OUTSIDE_GEOFENCE',
                422,
                'The reported location is outside the scheduled work location.',
            );
        }

        return [
            'distance_meters' => $distance,
            'result' => $outside ? 'outside' : 'inside',
        ];
    }

    /**
     * The one location whose geofence contains the position, or the first
     * location when none does. An inaccurate position is left to validate().
     *
     * @param  non-empty-list<WorkLocation>  $locations
     */
    public function match(
        array $locations,
        AttendancePolicy $policy,
        float $latitude,
        float $longitude,
        float $accuracyMeters,
    ): WorkLocation {
        $matches = array_values(array_filter(
            $locations,
            fn (WorkLocation $location): bool => $this->contains($location, $latitude, $longitude),
        ));
        if (count($matches) > 1 && $accuracyMeters <= (float) $policy->max_gps_accuracy_meters) {
            throw new AttendanceCommandException(
                'AMBIGUOUS_ATTENDANCE_LOCATION',
                422,
                'The reported location is inside more than one attendance location.',
            );
        }

        return $matches[0] ?? $locations[0];
    }

    public function contains(WorkLocation $location, float $latitude, float $longitude): bool
    {
        return $location->hasUsableGeofence() && $this->distanceMeters(
            $latitude,
            $longitude,
            (float) $location->latitude,
            (float) $location->longitude,
        ) <= (int) $location->geofence_radius_meters;
    }

    private function distanceMeters(
        float $latitude,
        float $longitude,
        float $centerLatitude,
        float $centerLongitude,
    ): float {
        $earthRadiusMeters = 6371008.8;
        $latitudeDelta = deg2rad($centerLatitude - $latitude);
        $longitudeDelta = deg2rad($centerLongitude - $longitude);
        $latitudeRadians = deg2rad($latitude);
        $centerLatitudeRadians = deg2rad($centerLatitude);
        $haversine = sin($latitudeDelta / 2) ** 2
            + cos($latitudeRadians) * cos($centerLatitudeRadians)
            * sin($longitudeDelta / 2) ** 2;

        return 2 * $earthRadiusMeters * asin(min(1, sqrt($haversine)));
    }
}
