<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\Api\V1\EmployeeOwnContractResource;
use App\Http\Resources\Api\V1\EmployeeOwnDocumentResource;
use App\Models\User;
use App\Services\Authentication\EmployeeUserLinkService;
use App\Services\HrCore\EmployeeDocumentService;
use App\Services\HrCore\EmploymentContractService;
use App\Services\HrCore\PrivateFileLinkService;
use App\Tenancy\TenantContext;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\StreamedResponse;

class EmployeeOwnFilesController extends Controller
{
    public function __construct(
        private readonly TenantContext $tenantContext,
        private readonly EmployeeUserLinkService $links,
        private readonly EmploymentContractService $contracts,
        private readonly EmployeeDocumentService $documents,
    ) {}

    public function contracts(Request $request): JsonResponse
    {
        return EmployeeOwnContractResource::collection($this->contracts->contracts($this->employeeId($request)))
            ->response()->header('Cache-Control', 'private, no-store');
    }

    public function documents(Request $request): JsonResponse
    {
        return EmployeeOwnDocumentResource::collection(
            $this->documents->documents($this->employeeId($request))->where('shared_with_employee', true)->values(),
        )->response()->header('Cache-Control', 'private, no-store');
    }

    public function download(Request $request, string $document): StreamedResponse
    {
        $employeeId = $this->employeeId($request);
        abort_unless($this->documents->document($employeeId, $document)->shared_with_employee, 404);

        return $this->documents->download($employeeId, $document);
    }

    public function link(Request $request, string $document, PrivateFileLinkService $links): JsonResponse
    {
        $user = $request->user();
        abort_unless($user instanceof User, 401);

        return response()->json(['data' => $links->forOwnDocument($user, $document)])
            ->header('Cache-Control', 'private, no-store');
    }

    private function employeeId(Request $request): string
    {
        $user = $request->user();
        abort_unless($user instanceof User, 401);
        $link = $this->links->currentForUser($this->tenantContext->current(), $user);
        abort_if($link === null, 403);

        return (string) $link->employee_id;
    }
}
