<?php

namespace App\Http\Resources\Api\V1;

use DateTimeZone;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class AttendanceTodayResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'occurrence' => $this->resource['occurrence'] === null
                ? null
                : (new AttendanceRecordResource($this->resource['occurrence']))->resolve($request),
            'candidate_work_date' => $this->resource['candidate_work_date'],
            'timezone' => $this->resource['timezone'],
            'can_clock_in' => $this->resource['can_clock_in'],
            'can_clock_out' => $this->resource['can_clock_out'],
            'reason' => $this->resource['reason'],
            'reason_detail' => $this->resource['reason_detail'] ?? null,
            'clock_in_opens_at' => $this->instant('clock_in_opens_at'),
            'clock_in_closes_at' => $this->instant('clock_in_closes_at'),
            'clock_out_on_time_from' => $this->instant('clock_out_on_time_from'),
            'geofence' => $this->resource['geofence'] ?? null,
            'geofences' => $this->resource['geofences'] ?? [],
        ];
    }

    private function instant(string $key): ?string
    {
        return ($this->resource[$key] ?? null)?->setTimezone(new DateTimeZone('UTC'))->format('Y-m-d\TH:i:s.u\Z');
    }
}
