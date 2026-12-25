<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\SuspendEmployeeAccountRequest;
use App\Models\Employee;
use App\Models\EmployeeUserLink;
use App\Models\User;
use App\Services\Authentication\EmployeeUserLinkService;
use App\Tenancy\TenantContext;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class EmployeeAccountController extends Controller
{
    public function __construct(
        private readonly EmployeeUserLinkService $links,
        private readonly TenantContext $tenantContext,
    ) {}

    public function show(string $employee): JsonResponse
    {
        $tenant = $this->tenantContext->current();
        Employee::withTrashed()->where('tenant_id', $tenant->getKey())->findOrFail($employee);

        return $this->account($employee, $this->links->activeForEmployee($tenant, $employee));
    }

    public function suspend(SuspendEmployeeAccountRequest $request, string $employee): JsonResponse
    {
        return $this->account($employee, $this->links->suspend(
            $this->tenantContext->current(), $employee, $this->actor($request), $request->validated('reason'),
        ));
    }

    public function restore(Request $request, string $employee): JsonResponse
    {
        return $this->account($employee, $this->links->restore(
            $this->tenantContext->current(), $employee, $this->actor($request),
        ));
    }

    private function account(string $employeeId, ?EmployeeUserLink $link): JsonResponse
    {
        return response()->json(['data' => [
            'employee_id' => $employeeId,
            'link_id' => $link === null ? null : (string) $link->getKey(),
            'status' => match (true) {
                $link === null => 'none',
                $this->links->isSuspended($link) => 'suspended',
                default => 'active',
            },
        ]]);
    }

    private function actor(Request $request): User
    {
        $actor = $request->user();
        abort_unless($actor instanceof User, 401);

        return $actor;
    }
}
