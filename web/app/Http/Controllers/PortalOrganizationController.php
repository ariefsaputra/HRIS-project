<?php

namespace App\Http\Controllers;

use App\Http\Controllers\Concerns\RendersPortalPages;
use App\Http\Controllers\Concerns\TranslatesServiceErrors;
use App\Http\Requests\Api\V1\CompanyProfileRequest;
use App\Http\Requests\Api\V1\DepartmentRequest;
use App\Http\Requests\Api\V1\PositionRequest;
use App\Http\Requests\Api\V1\WorkLocationRequest;
use App\Models\Department;
use App\Models\EmployeeAssignment;
use App\Models\Position;
use App\Models\Tenant;
use App\Models\WorkLocation;
use App\Services\HrCore\CompanyProfileService;
use App\Services\HrCore\OrganizationService;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response as HttpResponse;

class PortalOrganizationController extends Controller
{
    use RendersPortalPages, TranslatesServiceErrors;

    public function __construct(private readonly OrganizationService $organization) {}

    public function show(Request $request): HttpResponse
    {
        $context = $this->approvalContext($request);
        $tenant = $context['tenant'];

        return $this->renderPage($request, 'Organization', [
            ...$context['props'],
            'organization' => $tenant === null ? null : $this->structure($tenant, $context['props']['canDecide']),
        ])->toResponse($request)->header('Cache-Control', 'private, no-store');
    }

    public function updateCompany(CompanyProfileRequest $request, string $tenant, CompanyProfileService $service): RedirectResponse
    {
        $service->update($request->validated());

        return back();
    }

    public function storeDepartment(DepartmentRequest $request, string $tenant): RedirectResponse
    {
        $this->translated(fn () => $this->organization->createDepartment($request->validated()));

        return back();
    }

    public function updateDepartment(DepartmentRequest $request, string $tenant, string $department): RedirectResponse
    {
        $this->translated(fn () => $this->organization->updateDepartment($department, $request->validated()));

        return back();
    }

    public function storePosition(PositionRequest $request, string $tenant): RedirectResponse
    {
        $this->translated(fn () => $this->organization->createPosition($request->validated()));

        return back();
    }

    public function updatePosition(PositionRequest $request, string $tenant, string $position): RedirectResponse
    {
        $this->translated(fn () => $this->organization->updatePosition($position, $request->validated()));

        return back();
    }

    public function updateLocation(WorkLocationRequest $request, string $tenant, string $location): RedirectResponse
    {
        $this->translated(fn () => $this->organization->updateWorkLocation($location, $request->validated()));

        return back();
    }

    /**
     * @return array<string, mixed>
     */
    private function structure(Tenant $tenant, bool $canManage): array
    {
        $today = today()->toDateString();
        $assignments = EmployeeAssignment::query()->where('tenant_id', $tenant->id)
            ->whereHas('employee', fn ($query) => $query->where('status', 'active'))
            ->whereDate('effective_from', '<=', $today)
            ->where(fn ($query) => $query->whereNull('effective_to')->orWhereDate('effective_to', '>=', $today))
            ->get(['department_id', 'position_id', 'work_location_id']);
        $members = fn (string $column): array => $assignments->whereNotNull($column)->countBy($column)->all();
        $byDepartment = $members('department_id');
        $byPosition = $members('position_id');
        $byLocation = $members('work_location_id');
        $url = fn (string $name, string $id): ?string => $canManage ? route($name, [$tenant->id, $id]) : null;
        $profile = $tenant->companyProfile;

        return [
            'company' => [
                'company_name' => $tenant->name,
                'legal_name' => $profile?->legal_name,
                'address' => $profile?->address,
                'email' => $profile?->email,
                'phone' => $profile?->phone,
                'timezone' => $profile?->timezone,
            ],
            'departments' => Department::query()->where('tenant_id', $tenant->id)->orderBy('name')->get()
                ->map(fn (Department $item): array => [
                    ...$item->only(['id', 'code', 'name', 'description', 'parent_id', 'is_active']),
                    'members' => $byDepartment[$item->id] ?? 0,
                    'update_url' => $url('portal.organization.departments.update', $item->id),
                ]),
            'positions' => Position::query()->where('tenant_id', $tenant->id)->orderBy('name')->get()
                ->map(fn (Position $item): array => [
                    ...$item->only(['id', 'code', 'name', 'description', 'department_id', 'is_active']),
                    'members' => $byPosition[$item->id] ?? 0,
                    'update_url' => $url('portal.organization.positions.update', $item->id),
                ]),
            'locations' => WorkLocation::query()->where('tenant_id', $tenant->id)->orderBy('name')->get()
                ->map(fn (WorkLocation $item): array => [
                    ...$item->only(['id', 'code', 'name', 'address', 'geofence_radius_meters', 'is_active']),
                    'members' => $byLocation[$item->id] ?? 0,
                    'update_url' => $url('portal.organization.locations.update', $item->id),
                ]),
            'urls' => $canManage ? [
                'company' => route('portal.organization.company', $tenant->id),
                'department' => route('portal.organization.departments.store', $tenant->id),
                'position' => route('portal.organization.positions.store', $tenant->id),
                'location' => route('portal.settings', ['tenant' => $tenant->id]),
            ] : null,
        ];
    }
}
