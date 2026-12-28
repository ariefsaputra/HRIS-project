<?php

namespace App\Http\Controllers;

use App\Http\Controllers\Concerns\PresentsAttendanceSetup;
use App\Models\AttendanceShift;
use App\Services\Attendance\AttendanceSchedulingService;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

class PortalWorkScheduleController extends Controller
{
    use PresentsAttendanceSetup;

    /** Creates a weekly schedule and the one fixed shift it uses on every working day. */
    public function store(Request $request, string $tenant, AttendanceSchedulingService $scheduling): RedirectResponse
    {
        $input = $request->validate([
            'name' => ['required', 'string', 'max:255'],
            'working_days' => ['required', 'array', 'min:1', 'max:7'],
            'working_days.*' => ['required', 'integer', 'between:1,7', 'distinct'],
            'start_time' => ['required', 'date_format:H:i'],
            'end_time' => ['required', 'date_format:H:i', 'different:start_time'],
            'late_grace_minutes' => ['required', 'integer', 'between:0,240'],
            'early_departure_grace_minutes' => ['required', 'integer', 'between:0,240'],
            'break_start_time' => ['nullable', 'required_with:break_end_time', 'date_format:H:i'],
            'break_end_time' => ['nullable', 'required_with:break_start_time', 'date_format:H:i'],
        ], [
            'working_days.required' => 'Pilih minimal satu hari kerja.',
            'end_time.different' => 'Jam pulang harus berbeda dari jam masuk.',
            'break_start_time.required_with' => 'Isi jam mulai istirahat.',
            'break_end_time.required_with' => 'Isi jam selesai istirahat.',
        ]);

        $breaks = $this->breaks($input);
        $workingDays = array_map(intval(...), $input['working_days']);
        $code = 'JDW-'.Str::upper(Str::random(10));

        DB::transaction(function () use ($input, $breaks, $workingDays, $code, $scheduling): void {
            $shift = $scheduling->createShift([
                'code' => $code,
                'name' => $input['name'],
                'kind' => AttendanceShift::KIND_FIXED,
                'start_time' => $input['start_time'],
                'end_time' => $input['end_time'],
                'ends_next_day' => $input['end_time'] < $input['start_time'],
                'late_grace_minutes' => (int) $input['late_grace_minutes'],
                'early_departure_grace_minutes' => (int) $input['early_departure_grace_minutes'],
                'breaks' => $breaks,
            ]);
            $scheduling->createSchedule([
                'code' => $code,
                'name' => $input['name'],
                'days' => array_map(fn (int $day): array => [
                    'day_of_week' => $day,
                    'is_working_day' => in_array($day, $workingDays, true),
                    'shift_id' => in_array($day, $workingDays, true) ? (string) $shift->getKey() : null,
                ], range(1, 7)),
            ]);
        });

        return $this->attendanceSetupRedirect($tenant);
    }

    /**
     * @param  array<string, mixed>  $input
     * @return list<array{start_offset_minutes: int, end_offset_minutes: int, is_paid: bool}>
     */
    private function breaks(array $input): array
    {
        if (blank($input['break_start_time'] ?? null)) {
            return [];
        }

        // Offsets count from the start of the shift, which may pass midnight.
        $offset = function (string $time) use ($input): int {
            [$hour, $minute] = array_map(intval(...), explode(':', $time));
            [$startHour, $startMinute] = array_map(intval(...), explode(':', $input['start_time']));

            return ($hour * 60 + $minute - $startHour * 60 - $startMinute + 1440) % 1440;
        };
        $start = $offset($input['break_start_time']);
        $end = $offset($input['break_end_time']);
        if ($end <= $start || $end > $offset($input['end_time'])) {
            throw ValidationException::withMessages([
                'break_end_time' => 'Istirahat harus berada di antara jam masuk dan jam pulang.',
            ]);
        }

        return [['start_offset_minutes' => $start, 'end_offset_minutes' => $end, 'is_paid' => false]];
    }
}
