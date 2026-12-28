<?php

namespace App\Services\HrCore;

use App\Models\AttendanceDefaultConfiguration;
use App\Models\AttendanceWorkSchedule;
use App\Models\Department;
use App\Models\Employee;
use App\Models\LeaveApprovalWorkflowStep;
use App\Models\LeaveType;
use App\Models\PayrollWorkdayVersion;
use App\Models\Position;
use App\Models\StatutoryPayrollSetting;
use App\Models\Tenant;
use App\Models\WorkLocation;
use App\Services\Attendance\ScheduleTimeResolver;
use App\Services\Overtime\OvertimeService;
use Illuminate\Support\Collection;

/**
 * Measures how much of the data a company needs before daily HR work has been filled in.
 *
 * Every required item counts equally towards the percentage. Optional items are listed but not counted.
 */
class CompanySetupService
{
    public function __construct(
        private readonly ScheduleTimeResolver $timeResolver,
        private readonly OvertimeService $overtime,
    ) {}

    /**
     * @return array{percentage: int, completed: int, total: int, steps: list<array{key: string, items: list<array{key: string, required: bool, done: bool}>}>}
     */
    public function progress(Tenant $tenant): array
    {
        $profile = $tenant->companyProfile;
        $has = fn (string $model): bool => $model::query()->where('tenant_id', $tenant->id)->exists();
        $hasActive = fn (string $model): bool => $model::query()->where('tenant_id', $tenant->id)->where('is_active', true)->exists();

        $steps = [
            $this->step('company', [
                'address' => filled($profile?->address),
                'email' => filled($profile?->email),
                'phone' => filled($profile?->phone),
                'timezone' => $this->hasChosenTimezone($profile?->timezone),
            ], ['legal_name' => filled($profile?->legal_name)]),
            $this->step('organization', [
                'department' => $hasActive(Department::class),
                'position' => $hasActive(Position::class),
            ]),
            $this->step('attendance', [
                'location' => $this->attendanceLocations($tenant)->isNotEmpty(),
                'schedule' => $hasActive(AttendanceWorkSchedule::class),
                'attendance_default' => $has(AttendanceDefaultConfiguration::class),
            ]),
            $this->step('approval', [
                'leave_type' => $hasActive(LeaveType::class),
                'leave_workflow' => $has(LeaveApprovalWorkflowStep::class),
                'overtime_workflow' => $this->overtime->workflow($tenant)->isNotEmpty(),
            ]),
            $this->step('employees', [
                'employee' => Employee::query()->where('tenant_id', $tenant->id)->where('status', 'active')->exists(),
            ], [
                'payroll_workdays' => $has(PayrollWorkdayVersion::class),
                'payroll_rules' => $has(StatutoryPayrollSetting::class),
            ]),
        ];

        $required = collect($steps)->pluck('items')->flatten(1)->where('required', true);
        $completed = $required->where('done', true)->count();

        return [
            // Rounded down, so 100% is only shown when nothing is missing.
            'percentage' => intdiv($completed * 100, $required->count()),
            'completed' => $completed,
            'total' => $required->count(),
            'steps' => $steps,
        ];
    }

    /**
     * Active locations employees can clock in at: a point, a radius, and a timezone are all set.
     *
     * @return Collection<int, WorkLocation>
     */
    public function attendanceLocations(Tenant $tenant): Collection
    {
        return WorkLocation::query()->where('tenant_id', $tenant->id)->where('is_active', true)
            ->with('attendanceSettings')->orderBy('name')->get()
            ->filter(fn (WorkLocation $location): bool => $location->hasUsableGeofence()
                && $location->attendanceSettings !== null
                && $this->timeResolver->isValidIanaTimezone($location->attendanceSettings->timezone))
            ->values();
    }

    /** Registration stores UTC when no timezone was chosen, so UTC still needs the owner's attention. */
    private function hasChosenTimezone(?string $timezone): bool
    {
        return $timezone !== null && $timezone !== 'UTC' && $this->timeResolver->isValidIanaTimezone($timezone);
    }

    /**
     * @param  array<string, bool>  $required
     * @param  array<string, bool>  $optional
     * @return array{key: string, items: list<array{key: string, required: bool, done: bool}>}
     */
    private function step(string $key, array $required, array $optional = []): array
    {
        $items = [];
        foreach ([[$required, true], [$optional, false]] as [$group, $isRequired]) {
            foreach ($group as $item => $done) {
                $items[] = ['key' => $item, 'required' => $isRequired, 'done' => $done];
            }
        }

        return ['key' => $key, 'items' => $items];
    }
}
