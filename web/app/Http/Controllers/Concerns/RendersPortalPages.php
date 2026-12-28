<?php

namespace App\Http\Controllers\Concerns;

use App\Models\Employee;
use App\Models\Tenant;
use App\Models\User;
use App\Services\Attendance\ScheduleTimeResolver;
use Illuminate\Http\Request;
use Illuminate\Support\Collection;
use Inertia\Inertia;
use Inertia\Response;

trait RendersPortalPages
{
    private function canAccessPortal(User $user): bool
    {
        return $user->isActive()
            && $user->hasVerifiedEmail()
            && $user->activeTenants()->wherePivotIn('role', ['owner', 'hr'])->exists();
    }

    /**
     * @param  array<string, array<int, string>>  $rules
     * @return array{user: User, tenant: Tenant|null, status: string|null, search: string|null, input: array<string, mixed>, props: array<string, mixed>}
     */
    private function approvalContext(Request $request, string $statuses = 'pending,approved,rejected,cancelled', array $rules = []): array
    {
        $user = $request->user();
        abort_unless($user instanceof User && $this->canAccessPortal($user), 403);
        $input = $request->validate([
            'tenant' => ['nullable', 'uuid'],
            'status' => ['nullable', 'in:'.$statuses],
            'search' => ['nullable', 'string', 'max:255'],
            ...$rules,
        ], ['to.after_or_equal' => 'Tanggal akhir tidak boleh sebelum tanggal awal.']);
        $tenants = $user->activeTenants()->wherePivotIn('role', ['owner', 'hr'])
            ->orderBy('tenants.name')->get();
        $tenantId = $input['tenant'] ?? ($tenants->count() === 1 ? $tenants->first()->id : null);
        $tenant = $tenantId === null ? null : $tenants->firstWhere('id', $tenantId);
        abort_if($tenantId !== null && $tenant === null, 404);

        return [
            'user' => $user,
            'tenant' => $tenant,
            'status' => $input['status'] ?? null,
            'search' => $input['search'] ?? null,
            'input' => $input,
            'props' => [
                'tenants' => $tenants->map(fn ($item) => ['id' => $item->id, 'name' => $item->name, 'role' => $item->pivot->role]),
                'selectedTenantId' => $tenant?->id,
                'canDecide' => $tenant?->pivot->role === 'owner',
                'status' => $input['status'] ?? '',
                'search' => $input['search'] ?? '',
            ],
        ];
    }

    /**
     * @return array{employee_name: string, employee_number: string}
     */
    private function employeeIdentity(Employee $employee): array
    {
        return [
            'employee_name' => $employee->display_name ?: trim($employee->first_name.' '.$employee->last_name),
            'employee_number' => $employee->employee_number,
        ];
    }

    private function companyTimezone(?Tenant $tenant, ScheduleTimeResolver $timeResolver): string
    {
        $timezone = $tenant?->companyProfile?->timezone;

        return is_string($timezone) && $timeResolver->isValidIanaTimezone($timezone) ? $timezone : 'UTC';
    }

    /**
     * @return Collection<int, array{id: int, name: string}>
     */
    private function activeOwners(Tenant $tenant): Collection
    {
        return $tenant->users()->wherePivot('role', 'owner')->wherePivot('status', 'active')->orderBy('name')->get()
            ->map(fn (User $owner): array => ['id' => $owner->id, 'name' => $owner->name]);
    }

    private function renderPage(Request $request, string $page, array $props = []): Response
    {
        $user = $request->user();
        abort_unless($user instanceof User && $this->canAccessPortal($user), 403);

        return Inertia::render('Portal/'.$page, [
            'name' => $user->name,
            'logoutUrl' => route('portal.logout'),
            'navigation' => [
                'dashboard' => route('portal.dashboard'),
                'employees' => route('portal.employees'),
                'organization' => route('portal.organization'),
                'attendance' => route('portal.attendance'),
                'leave' => route('portal.leave'),
                'overtime' => route('portal.overtime'),
                'announcements' => route('portal.announcements'),
                'payroll' => route('portal.payroll'),
                'reports' => route('portal.reports'),
                'settings' => route('portal.settings'),
            ],
            ...$props,
        ]);
    }
}
