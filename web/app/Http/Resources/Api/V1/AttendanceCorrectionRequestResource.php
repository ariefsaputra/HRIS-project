<?php

namespace App\Http\Resources\Api\V1;

use App\Models\AttendanceCorrectionRequest;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class AttendanceCorrectionRequestResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        /** @var AttendanceCorrectionRequest $item */
        $item = $this->resource;
        $employee = $item->employee;

        return [
            'id' => $item->id,
            'attendance_record_id' => $item->attendance_record_id,
            'employee' => [
                'id' => $employee->id,
                'employee_number' => $employee->employee_number,
                'display_name' => $employee->display_name ?: trim($employee->first_name.' '.$employee->last_name),
            ],
            'work_date' => $item->record->work_date->toDateString(),
            'timezone' => $item->record->timezone,
            'clocked_in_at' => $item->record->clocked_in_at?->utc()->format('Y-m-d\TH:i:s.u\Z'),
            'proposed_clocked_out_at' => $item->proposed_clocked_out_at->utc()->format('Y-m-d\TH:i:s.u\Z'),
            'reason' => $item->reason,
            'status' => $item->status,
            'decision_reason' => $item->decision_reason,
            'decided_at' => $item->decided_at?->toISOString(),
            'created_at' => $item->created_at?->toISOString(),
        ];
    }
}
