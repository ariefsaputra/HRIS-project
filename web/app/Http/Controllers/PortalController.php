<?php

namespace App\Http\Controllers;

use App\Http\Controllers\Concerns\RendersPortalPages;
use App\Http\Controllers\Concerns\TranslatesServiceErrors;
use App\Http\Requests\Api\V1\AttendanceDefaultConfigurationRequest;
use App\Models\AttendanceCorrectionRequest;
use App\Models\AttendanceDefaultConfiguration;
use App\Models\AttendanceRecord;
use App\Models\AttendanceWorkSchedule;
use App\Models\CompanyHoliday;
use App\Models\Employee;
use App\Models\EmployeeAttendanceLocationAssignment;
use App\Models\EmployeeDocument;
use App\Models\EmployeeInvitation;
use App\Models\EmployeeInvitationOutbox;
use App\Models\EmployeeSalary;
use App\Models\EmploymentContract;
use App\Models\HrInvitation;
use App\Models\LeaveBalance;
use App\Models\LeaveRequest;
use App\Models\LeaveType;
use App\Models\OvertimeRequest;
use App\Models\Tenant;
use App\Models\User;
use App\Models\WorkLocation;
use App\Services\Attendance\AttendanceCorrectionRequestService;
use App\Services\Attendance\AttendanceDefaultConfigurationService;
use App\Services\Attendance\AttendanceReportService;
use App\Services\Attendance\ScheduleTimeResolver;
use App\Services\Authentication\EmployeeUserLinkService;
use App\Services\Authentication\HrUserService;
use App\Services\DashboardActivityService;
use App\Services\HrCore\CompanyHolidayService;
use App\Services\HrCore\EmployeeDocumentService;
use App\Services\HrCore\EmployeeService;
use App\Services\HrCore\EmploymentContractService;
use App\Services\Leave\LeaveBalanceService;
use App\Services\Leave\LeaveRequestService;
use App\Services\Leave\LeaveWorkflowService;
use App\Services\Overtime\OvertimeService;
use App\Services\Payroll\EmployeeSalaryService;
use App\Services\Payroll\StatutoryPayrollSettingService;
use App\Services\ReportSummaryService;
use App\Tenancy\TenantContext;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;
use Inertia\Inertia;
use Inertia\Response;
use Symfony\Component\HttpFoundation\Response as HttpResponse;

class PortalController extends Controller
{
    use RendersPortalPages;
    use TranslatesServiceErrors;

    public function login(Request $request): Response|RedirectResponse
    {
        if ($request->user() instanceof User && $this->canAccessPortal($request->user())) {
            return redirect()->route('portal.dashboard');
        }

        return Inertia::render('Portal/Login', [
            'loginUrl' => route('portal.authenticate'),
            'forgotPasswordUrl' => route('password.request'),
            'registerUrl' => route('registration.create'),
        ]);
    }

    public function authenticate(Request $request): RedirectResponse
    {
        $credentials = $request->validate([
            'email' => ['required', 'string', 'email', 'max:255'],
            'password' => ['required', 'string'],
            'remember' => ['sometimes', 'boolean'],
        ]);
        $credentials['email'] = Str::lower(trim($credentials['email']));
        $remember = $request->boolean('remember');
        unset($credentials['remember']);

        if (! Auth::attemptWhen($credentials, fn (User $user): bool => $this->canAccessPortal($user), $remember)) {
            throw ValidationException::withMessages([
                'email' => 'Email atau kata sandi tidak sesuai, atau akun tidak memiliki akses portal.',
            ]);
        }

        $request->session()->regenerate();

        return redirect()->route('portal.dashboard');
    }

    public function dashboard(Request $request): Response
    {
        $user = $request->user();
        abort_unless($user instanceof User && $this->canAccessPortal($user), 403);

        return $this->renderPage($request, 'Dashboard', [
            'dashboard' => app(ReportSummaryService::class)->dashboard($user),
            'activity' => app(DashboardActivityService::class)->forUser($user),
        ]);
    }

    public function employees(Request $request, EmployeeService $service, TenantContext $tenantContext): HttpResponse
    {
        $user = $request->user();
        abort_unless($user instanceof User && $this->canAccessPortal($user), 403);
        $input = $request->validate([
            'tenant' => ['nullable', 'uuid'],
            'search' => ['nullable', 'string', 'max:255'],
        ]);
        $tenants = $user->activeTenants()->wherePivotIn('role', ['owner', 'hr'])
            ->orderBy('tenants.name')->get();
        $tenantId = $input['tenant'] ?? ($tenants->count() === 1 ? $tenants->first()->id : null);
        $tenant = $tenantId === null ? null : $tenants->firstWhere('id', $tenantId);
        abort_if($tenantId !== null && $tenant === null, 404);
        $employees = null;
        if ($tenant !== null) {
            $tenantContext->set($tenant);
            $employees = $service->employees(isset($input['search']) ? ['search' => $input['search']] : [])
                ->through(function (Employee $employee) use ($tenant): array {
                    $assignment = $employee->assignments->first(fn ($item) => $item->effective_from->toDateString() <= today()->toDateString()
                        && ($item->effective_to === null || $item->effective_to->toDateString() >= today()->toDateString()));

                    return [
                        'id' => $employee->id,
                        'employee_number' => $employee->employee_number,
                        'first_name' => $employee->first_name,
                        'last_name' => $employee->last_name,
                        'display_name' => $employee->display_name,
                        'email' => $employee->email,
                        'phone' => $employee->phone,
                        'birth_date' => $employee->birth_date?->toDateString(),
                        'gender' => $employee->gender,
                        'address' => $employee->address,
                        'join_date' => $employee->join_date?->toDateString(),
                        'status' => $employee->status,
                        'department' => $assignment?->department?->name,
                        'position' => $assignment?->position?->name,
                        'photo_url' => $this->employeePhotoUrl($tenant, $employee),
                        'profile_url' => route('portal.employees.profile', [$tenant->id, $employee->id]),
                        'update_url' => route('portal.employees.update', [$tenant->id, $employee->id]),
                        'status_url' => route('portal.employees.status', [$tenant->id, $employee->id]),
                        'destroy_url' => route('portal.employees.destroy', [$tenant->id, $employee->id]),
                    ];
                });
        }

        return $this->renderPage($request, 'Employees', [
            'tenants' => $tenants->map(fn ($item) => ['id' => $item->id, 'name' => $item->name, 'role' => $item->pivot->role]),
            'selectedTenantId' => $tenant?->id,
            'canEdit' => $tenant?->pivot->role === 'owner',
            'createUrl' => $tenant ? route('portal.employees.store', $tenant->id) : null,
            'import' => $tenant?->pivot->role === 'owner' ? [
                'url' => route('portal.employees.import', $tenant->id),
                'template_url' => route('portal.employees.import.template', $tenant->id),
            ] : null,
            'employees' => $employees,
            'search' => $input['search'] ?? '',
        ])->toResponse($request)->header('Cache-Control', 'private, no-store');
    }

    public function employeeProfile(Request $request, string $tenant, string $employee, EmployeeService $service, TenantContext $tenantContext, ScheduleTimeResolver $timeResolver, EmployeeUserLinkService $links, LeaveBalanceService $leaveBalances, LeaveWorkflowService $leaveWorkflow): HttpResponse
    {
        $company = $tenantContext->current();
        $employee = $service->employee($employee);
        $currentAssignment = $employee->assignments->first(fn ($item) => $item->effective_from->toDateString() <= today()->toDateString()
            && ($item->effective_to === null || $item->effective_to->toDateString() >= today()->toDateString()));
        $assignments = EmployeeAttendanceLocationAssignment::query()
            ->where('tenant_id', $company->id)->where('employee_id', $employee->id)
            ->with('workLocation')->orderByDesc('effective_from')->get();
        $locations = WorkLocation::query()->where('tenant_id', $company->id)->where('is_active', true)
            ->whereNotNull('latitude')->whereNotNull('longitude')->where('geofence_radius_meters', '>', 0)
            ->with('attendanceSettings')->orderBy('name')->get()
            ->filter(fn (WorkLocation $location): bool => $location->attendanceSettings !== null
                && $timeResolver->isValidIanaTimezone($location->attendanceSettings->timezone))
            ->map(fn (WorkLocation $location): array => [
                'id' => $location->id,
                'name' => $location->name,
                'timezone' => $location->attendanceSettings->timezone,
            ])->values();
        $canManage = $company->pivot->role === 'owner';
        $canAssign = $canManage && $employee->status === 'active';

        return $this->renderPage($request, 'EmployeeProfile', [
            'companyName' => $company->name,
            'backUrl' => route('portal.employees', ['tenant' => $company->id]),
            'employee' => [
                'name' => $employee->display_name ?: trim($employee->first_name.' '.$employee->last_name),
                'employee_number' => $employee->employee_number,
                'email' => $employee->email,
                'phone' => $employee->phone,
                'join_date' => $employee->join_date?->toDateString(),
                'status' => $employee->status,
                'department' => $currentAssignment?->department?->name,
                'position' => $currentAssignment?->position?->name,
                'primary_location' => $currentAssignment?->workLocation?->name,
            ],
            'photo' => $this->employeePhoto($company, $employee),
            'assignments' => $assignments->map(fn (EmployeeAttendanceLocationAssignment $item): array => [
                'id' => $item->id,
                'location' => $item->workLocation?->name,
                'effective_from' => $item->effective_from->toDateString(),
                'effective_to' => $item->effective_to?->toDateString(),
                'archived' => $item->archived_at !== null,
                'archive_url' => $canManage && $item->archived_at === null
                    ? route('portal.employees.additional-location.archive', [$company->id, $employee->id, $item->id]) : null,
            ]),
            'payroll' => $this->employeePayroll($request, $company, $employee),
            'files' => $this->employeeFiles($company, $employee),
            'leave' => $this->employeeLeave($company, $employee, $leaveBalances, $leaveWorkflow),
            'account' => $this->employeeAccount($company, $employee, $links),
            'locations' => $canAssign ? $locations : [],
            'canAssign' => $canAssign,
            'assignUrl' => $canAssign ? route('portal.employees.additional-location', [$company->id, $employee->id]) : null,
        ])->toResponse($request)->header('Cache-Control', 'private, no-store');
    }

    public function attendance(Request $request, AttendanceReportService $service, AttendanceCorrectionRequestService $corrections, TenantContext $tenantContext, ScheduleTimeResolver $timeResolver): HttpResponse
    {
        $context = $this->approvalContext($request, 'clocked_in,completed,missing_clock_out', [
            'from' => ['nullable', 'required_with:to', 'date_format:Y-m-d'],
            'to' => ['nullable', 'required_with:from', 'date_format:Y-m-d', 'after_or_equal:from'],
        ]);
        $tenant = $context['tenant'];
        $today = Carbon::now($this->companyTimezone($tenant, $timeResolver));
        $from = $context['input']['from'] ?? $today->copy()->subDays(6)->toDateString();
        $to = $context['input']['to'] ?? $today->toDateString();
        if (Carbon::parse($from)->diffInDays(Carbon::parse($to)) > 92) {
            throw ValidationException::withMessages(['to' => 'Rentang tanggal paling lama 93 hari.']);
        }

        $records = null;
        if ($tenant !== null) {
            $tenantContext->set($tenant);
            $records = $service->records($context['user'], array_filter([
                'from' => $from, 'to' => $to, 'status' => $context['status'], 'search' => $context['search'],
            ], fn (?string $value): bool => $value !== null))->through(fn (AttendanceRecord $record): array => [
                'id' => $record->id,
                ...$this->employeeIdentity($record->employee),
                'work_date' => $record->work_date->toDateString(),
                'timezone' => $record->timezone,
                'shift' => $record->shift?->name,
                'location' => $record->workLocation?->name,
                'clock_out_location' => $record->clockOutEvent?->workLocation?->name,
                'clocked_in_at' => $record->clocked_in_at?->utc()->toIso8601String(),
                'clocked_out_at' => $record->clocked_out_at?->utc()->toIso8601String(),
                'status' => $record->status,
                'late_minutes' => $record->late_minutes,
                'outside_window_reason' => $record->outsideWindowReason(),
                'early_departure_minutes' => $record->early_departure_minutes,
                'early_departure_reason' => $record->earlyDepartureReason(),
                'worked_minutes' => $record->worked_minutes,
                'corrected' => $record->corrected_at !== null,
            ]);
        }

        return $this->renderPage($request, 'Attendance', [
            ...$context['props'],
            'from' => $from,
            'to' => $to,
            'records' => $records,
            'correctionsUrl' => route('portal.attendance.corrections', $tenant === null ? [] : ['tenant' => $tenant->id]),
            'pendingCorrections' => $tenant === null ? 0 : ($corrections->statusCounts($tenant)[AttendanceCorrectionRequest::STATUS_PENDING] ?? 0),
        ])->toResponse($request)->header('Cache-Control', 'private, no-store');
    }

    public function attendanceCorrections(Request $request, AttendanceCorrectionRequestService $service): HttpResponse
    {
        $context = $this->approvalContext($request);
        $tenant = $context['tenant'];
        $canDecide = $context['props']['canDecide'];

        return $this->renderPage($request, 'AttendanceCorrections', [
            ...$context['props'],
            'pageUrl' => route('portal.attendance.corrections'),
            'requests' => $tenant === null ? null : $service->list($tenant, ['status' => $context['status'], 'search' => $context['search']], 15)
                ->through(fn (AttendanceCorrectionRequest $item): array => [
                    'id' => $item->id,
                    ...$this->employeeIdentity($item->employee),
                    'reason' => $item->reason,
                    'status' => $item->status,
                    'current_step' => null,
                    'step_count' => 1,
                    'decision_reason' => $item->status === AttendanceCorrectionRequest::STATUS_REJECTED ? $item->decision_reason : null,
                    'decision_url' => $canDecide && $item->status === AttendanceCorrectionRequest::STATUS_PENDING
                        ? route('portal.attendance.corrections.decide', [$tenant->id, $item->id]) : null,
                    'work_date' => $item->record->work_date->toDateString(),
                    'timezone' => $item->record->timezone,
                    'clocked_in_at' => $item->record->clocked_in_at?->utc()->toIso8601String(),
                    'proposed_clocked_out_at' => $item->proposed_clocked_out_at->utc()->toIso8601String(),
                ]),
            'counts' => $tenant === null ? null : $service->statusCounts($tenant),
            'missingSetup' => [],
        ])->toResponse($request)->header('Cache-Control', 'private, no-store');
    }

    public function leave(Request $request, LeaveRequestService $service, LeaveWorkflowService $workflow): HttpResponse
    {
        $context = $this->approvalContext($request);
        $tenant = $context['tenant'];
        $requests = $tenant === null ? null : $service->portalRequests($tenant, $context['status'], $context['search'])
            ->through(fn (LeaveRequest $item): array => [
                ...$this->approvalRow($item, $context['user'], $tenant, 'portal.leave'),
                'type' => $item->leaveType->name,
                'start_date' => $item->start_date->toDateString(),
                'end_date' => $item->end_date->toDateString(),
                'days' => (int) $item->start_date->diffInDays($item->end_date) + 1,
            ]);

        return $this->renderPage($request, 'Leave', [
            ...$context['props'],
            'requests' => $requests,
            'counts' => $tenant === null ? null : $service->statusCounts($tenant),
            'owners' => $context['props']['canDecide'] ? $this->activeOwners($tenant) : [],
            'settingsUrl' => $context['props']['canDecide'] ? route('portal.leave.settings', ['tenant' => $tenant->id]) : null,
            'missingSetup' => $tenant === null ? [] : array_values(array_filter([
                $workflow->activeLeaveTypes($tenant, ['per_page' => 1])->isEmpty() ? 'jenis cuti' : null,
                $workflow->workflow($tenant)->isEmpty() ? 'alur persetujuan cuti' : null,
            ])),
        ])->toResponse($request)->header('Cache-Control', 'private, no-store');
    }

    public function leaveSettings(Request $request, LeaveWorkflowService $workflow, CompanyHolidayService $holidays, ScheduleTimeResolver $timeResolver): HttpResponse
    {
        $context = $this->approvalContext($request, rules: ['year' => ['nullable', 'integer', 'between:2000,2100']]);
        $tenant = $context['tenant'];
        abort_if($tenant === null, 404);
        abort_unless($context['props']['canDecide'], 403);
        $year = (int) ($context['input']['year'] ?? Carbon::now($this->companyTimezone($tenant, $timeResolver))->year);

        return $this->renderPage($request, 'LeaveSettings', [
            'companyName' => $tenant->name,
            'pageUrl' => route('portal.leave.settings'),
            'tenantId' => $tenant->id,
            'types' => collect($workflow->leaveTypes($tenant, ['per_page' => 100])->items())->map(fn (LeaveType $type): array => [
                ...$type->only(['id', 'code', 'name', 'is_active', 'tracks_balance', 'annual_allocation_days', 'min_service_months', 'max_carryover_days']),
                'update_url' => route('portal.leave.settings.types.update', [$tenant->id, $type->id]),
            ]),
            'typeStoreUrl' => route('portal.leave.settings.types.store', $tenant->id),
            'owners' => $this->activeOwners($tenant),
            'workflow' => $workflow->workflow($tenant)->pluck('approver_user_id')->map(fn (int|string $id): int => (int) $id),
            'workflowUrl' => route('portal.leave.settings.workflow', $tenant->id),
            'year' => $year,
            'holidays' => $holidays->forYear($tenant, $year)->map(fn (CompanyHoliday $holiday): array => [
                'id' => $holiday->id,
                'date' => $holiday->date->toDateString(),
                'name' => $holiday->name,
                'delete_url' => route('portal.leave.settings.holidays.destroy', [$tenant->id, $holiday->id]),
            ]),
            'holidayStoreUrl' => route('portal.leave.settings.holidays.store', $tenant->id),
        ])->toResponse($request)->header('Cache-Control', 'private, no-store');
    }

    public function overtime(Request $request, OvertimeService $service, ScheduleTimeResolver $timeResolver): HttpResponse
    {
        $context = $this->approvalContext($request);
        $tenant = $context['tenant'];
        $timezone = $this->companyTimezone($tenant, $timeResolver);
        $requests = $tenant === null ? null : $service->portalRequests($tenant, $context['status'], $context['search'])
            ->through(fn (OvertimeRequest $item): array => [
                ...$this->approvalRow($item, $context['user'], $tenant, 'portal.overtime'),
                'source' => $item->source,
                'start_at' => $item->planned_start_at->utc()->toIso8601String(),
                'end_at' => $item->planned_end_at->utc()->toIso8601String(),
            ]);

        return $this->renderPage($request, 'Overtime', [
            ...$context['props'],
            'requests' => $requests,
            'counts' => $tenant === null ? null : $service->statusCounts($tenant),
            'missingSetup' => $tenant !== null && $service->workflow($tenant)->isEmpty() ? ['alur persetujuan lembur'] : [],
            'owners' => $context['props']['canDecide'] ? $this->activeOwners($tenant) : [],
            'timezone' => $timezone,
            'workflow' => $context['props']['canDecide'] ? [
                'approvers' => $service->workflow($tenant)->pluck('approver_user_id')->map(fn (int|string $id): int => (int) $id),
                'url' => route('portal.overtime.workflow', $tenant->id),
            ] : null,
        ])->toResponse($request)->header('Cache-Control', 'private, no-store');
    }

    public function settings(Request $request, TenantContext $tenantContext, AttendanceDefaultConfigurationService $configurations, ScheduleTimeResolver $timeResolver, HrUserService $hrUsers): HttpResponse
    {
        $user = $request->user();
        abort_unless($user instanceof User && $this->canAccessPortal($user), 403);
        $input = $request->validate(['tenant' => ['nullable', 'uuid']]);
        $tenants = $user->activeTenants()->wherePivotIn('role', ['owner', 'hr'])
            ->orderBy('tenants.name')->get();
        $tenantId = $input['tenant'] ?? ($tenants->count() === 1 ? $tenants->first()->id : null);
        $tenant = $tenantId === null ? null : $tenants->firstWhere('id', $tenantId);
        abort_if($tenantId !== null && $tenant === null, 404);
        $canManage = $tenant?->pivot->role === 'owner';
        $overview = null;
        $locations = [];
        $incompleteLocations = [];
        $schedules = [];
        if ($canManage) {
            $tenantContext->set($tenant);
            $config = $configurations->overview();
            $format = fn (?AttendanceDefaultConfiguration $item): ?array => $item === null ? null : [
                'location' => $item->workLocation->name,
                'schedule' => $item->workSchedule->name,
                'timezone' => $item->company_timezone,
                'effective_from' => $item->effective_from->toDateString(),
            ];
            $overview = [
                'active' => $format($config['active']),
                'upcoming' => $format($config['upcoming']),
                'next_effective_from' => $config['next_effective_from'],
            ];
            $locations = WorkLocation::query()->where('tenant_id', $tenant->id)->where('is_active', true)
                ->whereNotNull('latitude')->whereNotNull('longitude')->where('geofence_radius_meters', '>', 0)
                ->with('attendanceSettings')->orderBy('name')->get()
                ->filter(fn (WorkLocation $location): bool => $location->attendanceSettings !== null
                    && $timeResolver->isValidIanaTimezone($location->attendanceSettings->timezone))
                ->map(fn (WorkLocation $location): array => [
                    'id' => $location->id,
                    'name' => $location->name,
                    'timezone' => $location->attendanceSettings->timezone,
                ])->values();
            $incompleteLocations = WorkLocation::query()->where('tenant_id', $tenant->id)->where('is_active', true)
                ->whereNotIn('id', $locations->pluck('id'))->orderBy('name')->get()
                ->map(fn (WorkLocation $location): array => [
                    'id' => $location->id,
                    'name' => $location->name,
                    'timezone_url' => $location->hasUsableGeofence()
                        ? route('portal.settings.work-location.timezone', [$tenant->id, $location->id]) : null,
                ])->values();
            $schedules = AttendanceWorkSchedule::query()->where('tenant_id', $tenant->id)->where('is_active', true)
                ->orderBy('name')->get(['id', 'name', 'code']);
        }

        return $this->renderPage($request, 'Settings', [
            'tenants' => $tenants->map(fn ($item) => ['id' => $item->id, 'name' => $item->name, 'role' => $item->pivot->role]),
            'selectedTenantId' => $tenant?->id,
            'canManageDefaults' => $canManage,
            'defaultOverview' => $overview,
            'defaultLocations' => $locations,
            'incompleteLocations' => $incompleteLocations,
            'defaultSchedules' => $schedules,
            'workScheduleUrl' => $canManage ? route('portal.settings.work-schedule.store', $tenant->id) : null,
            'defaultUrl' => $canManage ? route('portal.settings.attendance-default', $tenant->id) : null,
            'hrAccess' => $canManage ? $this->hrAccess($tenant, $hrUsers) : null,
            'workLocationUrl' => $canManage ? route('portal.settings.work-location.store', $tenant->id) : null,
            'reverseGeocodeUrl' => $canManage ? route('portal.settings.work-location.reverse', $tenant->id) : null,
            'mapStyleUrl' => $canManage ? $this->mapStyleUrl() : null,
            'geocodingAvailable' => $canManage && filled(config('services.overpass.geocoding_key')),
        ])->toResponse($request)->header('Cache-Control', 'private, no-store');
    }

    /** Overpass when its maps-only key is set, otherwise the keyless OpenFreeMap style. */
    private function mapStyleUrl(): string
    {
        $key = trim((string) config('services.overpass.maps_public_key'));

        return $key === ''
            ? config('services.openfreemap.style_url')
            : 'https://api.overpass.ch/v1/'.rawurlencode($key).'/maps/styles/light.json?lang=en';
    }

    /**
     * @return Collection<int, array{id: int, name: string}>
     */
    private function activeOwners(Tenant $tenant): Collection
    {
        return $tenant->users()->wherePivot('role', 'owner')->wherePivot('status', 'active')->orderBy('name')->get()
            ->map(fn (User $owner): array => ['id' => $owner->id, 'name' => $owner->name]);
    }

    /**
     * @return array<string, mixed>
     */
    private function hrAccess(Tenant $tenant, HrUserService $hrUsers): array
    {
        return [
            'invite_url' => route('portal.settings.hr-users.invite', $tenant->id),
            'users' => collect($hrUsers->users($tenant, 100)->items())->map(fn (User $item): array => [
                'id' => (string) $item->id,
                'name' => $item->name,
                'email' => $item->email,
                'revoke_url' => route('portal.settings.hr-users.revoke', [$tenant->id, $item->id]),
            ]),
            'invitations' => $hrUsers->pendingInvitations($tenant)->map(fn (HrInvitation $item): array => [
                'id' => $item->id,
                'email' => $item->email,
                'expired' => ! $item->isOpen(),
                'sent' => $item->sent_at !== null,
                'expires_at' => $item->expires_at->toIso8601String(),
                'resend_url' => route('portal.settings.hr-users.resend', [$tenant->id, $item->id]),
                'cancel_url' => route('portal.settings.hr-users.cancel', [$tenant->id, $item->id]),
            ]),
        ];
    }

    public function storeAttendanceDefault(AttendanceDefaultConfigurationRequest $request, string $tenant, AttendanceDefaultConfigurationService $configurations): RedirectResponse
    {
        $actor = $request->user();
        abort_unless($actor instanceof User, 403);
        $this->translated(fn () => $configurations->create($request->validated(), $actor));

        return redirect()->route('portal.settings', ['tenant' => $tenant]);
    }

    public function logout(Request $request): RedirectResponse
    {
        Auth::logout();
        $request->session()->invalidate();
        $request->session()->regenerateToken();

        return redirect()->route('login');
    }

    /**
     * @return array{status: 'active'|'invited'|'expired'|'none', expires_at: ?string, delivery: 'sent'|'waiting'|'failed'|null, blocker: ?string, invite_url: ?string, resend_url: ?string, cancel_url: ?string}
     */
    private function employeeAccount(Tenant $company, Employee $employee, EmployeeUserLinkService $links): array
    {
        $account = [
            'status' => 'none',
            'expires_at' => null,
            'delivery' => null,
            'blocker' => null,
            'invite_url' => null,
            'resend_url' => null,
            'cancel_url' => null,
            'suspend_url' => null,
            'restore_url' => null,
        ];

        $link = $links->activeForEmployee($company, (string) $employee->id);

        if ($link !== null) {
            $suspended = $links->isSuspended($link);
            $action = $suspended ? 'restore' : 'suspend';

            return [
                ...$account,
                'status' => $suspended ? 'suspended' : 'active',
                "{$action}_url" => $company->pivot->role === 'owner'
                    ? route("portal.employees.account.{$action}", [$company->id, $employee->id])
                    : null,
            ];
        }

        $invitation = EmployeeInvitation::query()
            ->where('tenant_id', $company->id)
            ->where('employee_id', $employee->id)
            ->orderByDesc('created_at')
            ->orderByDesc('id')
            ->first();

        if ($invitation?->status === EmployeeInvitation::STATUS_PENDING && $invitation->expires_at->isFuture()) {
            $account['status'] = 'invited';
            $account['expires_at'] = $invitation->expires_at->toIso8601String();
            $delivery = EmployeeInvitationOutbox::query()
                ->where('tenant_id', $company->id)
                ->where('invitation_id', $invitation->id)
                ->orderByDesc('delivery_version')
                ->value('status');
            $account['delivery'] = match ($delivery) {
                EmployeeInvitationOutbox::STATUS_PROCESSED => 'sent',
                EmployeeInvitationOutbox::STATUS_FAILED => 'failed',
                default => 'waiting',
            };
        } elseif (in_array($invitation?->status, [EmployeeInvitation::STATUS_PENDING, EmployeeInvitation::STATUS_EXPIRED], true)) {
            $account['status'] = 'expired';
        }

        $account['blocker'] = match (true) {
            $company->pivot->role !== 'owner' => 'Hanya owner yang dapat mengirim undangan.',
            $employee->status !== 'active' => 'Hanya karyawan aktif yang dapat diundang.',
            filter_var($employee->email, FILTER_VALIDATE_EMAIL) === false => 'Isi email karyawan yang valid sebelum mengirim undangan.',
            ! $this->invitationsConfigured() => 'Pengiriman undangan belum disiapkan di server. Hubungi pengelola sistem.',
            default => null,
        };

        if ($account['status'] === 'invited') {
            if ($company->pivot->role === 'owner') {
                $account['cancel_url'] = route('portal.employees.invitations.cancel', [$company->id, $employee->id, $invitation->id]);
            }
            if ($account['blocker'] === null) {
                $account['resend_url'] = route('portal.employees.invitations.resend', [$company->id, $employee->id, $invitation->id]);
            }
        } elseif ($account['blocker'] === null) {
            $account['invite_url'] = route('portal.employees.invitations.store', [$company->id, $employee->id]);
        }

        return $account;
    }

    /**
     * @return array<string, mixed>|null
     */
    private function employeePayroll(Request $request, Tenant $company, Employee $employee): ?array
    {
        if ($company->pivot->role !== 'owner') {
            return null;
        }
        $profile = app(StatutoryPayrollSettingService::class)->profile($employee->id);

        return [
            'salaries' => collect(app(EmployeeSalaryService::class)->history($request->user(), $employee->id, 12)->items())
                ->map(fn (EmployeeSalary $salary): array => [
                    'id' => $salary->id,
                    'effective_date' => $salary->effective_date->toDateString(),
                    'monthly_amount' => $salary->monthly_amount,
                ]),
            'salary_url' => route('portal.payroll.employees.salary', [$company->id, $employee->id]),
            'profile' => $profile?->only(['ptkp_status', 'bpjs_employment', 'bpjs_pension', 'bpjs_health']),
            'profile_url' => route('portal.payroll.employees.profile', [$company->id, $employee->id]),
            'ptkp_statuses' => array_keys(config('statutory_payroll.ptkp')),
        ];
    }

    /**
     * @return array{url: string|null, store_url: string|null, delete_url: string|null}
     */
    private function employeePhoto(Tenant $company, Employee $employee): array
    {
        $canManage = $company->pivot->role === 'owner';

        return [
            'url' => $this->employeePhotoUrl($company, $employee),
            'store_url' => $canManage ? route('portal.employees.photo.store', [$company->id, $employee->id]) : null,
            'delete_url' => $canManage && $employee->profile_photo_path !== null ? route('portal.employees.photo.destroy', [$company->id, $employee->id]) : null,
        ];
    }

    private function employeePhotoUrl(Tenant $company, Employee $employee): ?string
    {
        $path = $employee->profile_photo_path;

        // The version changes with every upload, so a replaced photo shows at once.
        return $path === null ? null : route('portal.employees.photo', [$company->id, $employee->id, 'v' => substr(hash('sha256', $path), 0, 12)]);
    }

    /**
     * @return array<string, mixed>
     */
    private function employeeFiles(Tenant $company, Employee $employee): array
    {
        $canManage = $company->pivot->role === 'owner';

        return [
            'contracts' => app(EmploymentContractService::class)->contracts($employee->id)->sortByDesc('start_date')->values()
                ->map(fn (EmploymentContract $contract): array => [
                    ...$contract->only(['id', 'contract_number', 'contract_type', 'status', 'notes']),
                    'start_date' => $contract->start_date->toDateString(),
                    'end_date' => $contract->end_date?->toDateString(),
                    'update_url' => $canManage ? route('portal.employees.contracts.update', [$company->id, $employee->id, $contract->id]) : null,
                ]),
            'contract_url' => $canManage ? route('portal.employees.contracts.store', [$company->id, $employee->id]) : null,
            'documents' => app(EmployeeDocumentService::class)->documents($employee->id)->sortByDesc('created_at')->values()
                ->map(fn (EmployeeDocument $document): array => [
                    ...$document->only(['id', 'document_type', 'title', 'original_filename', 'size_bytes', 'shared_with_employee']),
                    'download_url' => $canManage ? route('portal.employees.documents.download', [$company->id, $employee->id, $document->id]) : null,
                    'share_url' => $canManage ? route('portal.employees.documents.share', [$company->id, $employee->id, $document->id]) : null,
                    'archive_url' => $canManage ? route('portal.employees.documents.archive', [$company->id, $employee->id, $document->id]) : null,
                ]),
            'document_url' => $canManage ? route('portal.employees.documents.store', [$company->id, $employee->id]) : null,
        ];
    }

    private function invitationsConfigured(): bool
    {
        foreach (['digest', 'signing'] as $ring) {
            $version = config("employee_invitations.{$ring}_active_key_version");
            $key = config("employee_invitations.{$ring}_keys")[$version] ?? null;

            if (! is_string($key) || strlen($key) < 32) {
                return false;
            }
        }

        return true;
    }

    /**
     * @return array<string, mixed>
     */
    private function approvalRow(LeaveRequest|OvertimeRequest $item, User $user, Tenant $tenant, string $routePrefix): array
    {
        $steps = $item->approvalSteps;
        $current = $item->status === 'pending' ? $steps->firstWhere('status', 'pending') : null;
        $canDecide = $tenant->pivot->role === 'owner'
            && $current !== null
            && (int) $current->approver_user_id === (int) $user->getKey();

        return [
            'id' => $item->id,
            ...$this->employeeIdentity($item->employee),
            'reason' => $item->reason,
            'status' => $item->status,
            'current_step' => $current === null ? null : (int) $current->step_order,
            'step_count' => $steps->count(),
            'decision_reason' => $steps->firstWhere('status', 'rejected')?->decision_reason,
            'decision_url' => $canDecide ? route($routePrefix.'.decide', [$tenant->id, $item->id]) : null,
            'current_approver_id' => $current === null ? null : (int) $current->approver_user_id,
            'reassign_url' => $tenant->pivot->role === 'owner' && $current !== null
                ? route($routePrefix.'.reassign', [$tenant->id, $item->id, $current->step_order]) : null,
        ];
    }

    /**
     * @return array<string, mixed>
     */
    private function employeeLeave(Tenant $tenant, Employee $employee, LeaveBalanceService $balances, LeaveWorkflowService $workflow): array
    {
        $types = collect($workflow->leaveTypes($tenant, ['per_page' => 100])->items());

        return [
            'balances' => collect($balances->ownerBalances($tenant, $employee->id)->items())->map(fn (LeaveBalance $balance): array => [
                'id' => $balance->id,
                'type' => $types->firstWhere('id', $balance->leave_type_id)?->name,
                ...$balance->only(['year', 'allocated_days', 'carried_over_days', 'reserved_days', 'used_days']),
                'available_days' => $balance->allocated_days - $balance->reserved_days - $balance->used_days,
            ]),
            'types' => $types->where('tracks_balance', true)->values()->map(fn (LeaveType $type): array => $type->only(['id', 'name'])),
            // The page replaces the placeholders with the chosen type and year.
            'allocateUrl' => $tenant->pivot->role === 'owner'
                ? route('portal.employees.leave-balance', [$tenant->id, $employee->id, '00000000-0000-0000-0000-000000000000', 0]) : null,
        ];
    }
}
