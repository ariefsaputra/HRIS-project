<?php

namespace App\Services\HrCore;

use App\Models\Tenant;
use App\Models\User;
use App\Services\Authentication\EmployeeUserLinkService;
use App\Services\Payroll\PayslipPdfService;
use App\Services\Payroll\PayslipService;
use App\Tenancy\TenantContext;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\URL;
use Symfony\Component\HttpFoundation\Response;
use Symfony\Component\HttpFoundation\StreamedResponse;

/**
 * Short-lived links that let a phone open a private file in its browser, where
 * the API token is not available. Access is checked again when the link opens.
 */
class PrivateFileLinkService
{
    private const LIFETIME_SECONDS = 120;

    public function __construct(
        private readonly TenantContext $tenantContext,
        private readonly EmployeeUserLinkService $links,
        private readonly EmployeeDocumentService $documents,
        private readonly PayslipService $payslips,
        private readonly PayslipPdfService $payslipPdf,
    ) {}

    /**
     * @return array{url: string, expires_at: string}
     */
    public function forOwnDocument(User $user, string $documentId): array
    {
        $tenant = $this->tenantContext->current();
        $this->sharedDocumentOwner($tenant, $user, $documentId);

        return $this->signed('employee-documents.open', $tenant, $user, ['document' => $documentId]);
    }

    /**
     * @return array{url: string, expires_at: string}
     */
    public function forOwnPayslip(User $user, string $payslipId): array
    {
        $this->payslips->employeeShow($user, $payslipId);

        return $this->signed('employee-payslips.open', $this->tenantContext->current(), $user, ['payslip' => $payslipId]);
    }

    /**
     * @return array{url: string, expires_at: string}
     */
    public function forManagedDocument(User $user, string $employeeId, string $documentId): array
    {
        $this->documents->document($employeeId, $documentId);

        return $this->signed('managed-documents.open', $this->tenantContext->current(), $user, [
            'employee' => $employeeId, 'document' => $documentId,
        ]);
    }

    public function openOwnDocument(Tenant $tenant, User $user, string $documentId): StreamedResponse
    {
        abort_unless($user->isActive(), 404);
        $this->tenantContext->set($tenant);

        return $this->documents->download($this->sharedDocumentOwner($tenant, $user, $documentId), $documentId);
    }

    public function openOwnPayslip(Tenant $tenant, User $user, string $payslipId): Response
    {
        abort_unless($user->isActive(), 404);
        $this->tenantContext->set($tenant);

        return $this->payslipPdf->download($user, $this->payslips->employeeShow($user, $payslipId));
    }

    public function openManagedDocument(Tenant $tenant, User $user, string $employeeId, string $documentId): StreamedResponse
    {
        abort_unless($user->isActive() && $user->hasVerifiedEmail(), 404);
        abort_unless(DB::table('tenant_memberships')->where('tenant_id', $tenant->getKey())
            ->where('user_id', $user->getKey())->where('role', 'owner')->where('status', 'active')->exists(), 404);
        $this->tenantContext->set($tenant);

        return $this->documents->download($employeeId, $documentId);
    }

    /**
     * @param  array<string, string>  $file
     * @return array{url: string, expires_at: string}
     */
    private function signed(string $route, Tenant $tenant, User $user, array $file): array
    {
        $expiresAt = now()->addSeconds(self::LIFETIME_SECONDS);

        return [
            // The path alone is signed so the link survives a TLS-terminating proxy.
            'url' => url(URL::temporarySignedRoute($route, $expiresAt, [
                'tenant' => $tenant->getKey(), 'user' => $user->getKey(), ...$file,
            ], absolute: false)),
            'expires_at' => $expiresAt->toISOString(),
        ];
    }

    private function sharedDocumentOwner(Tenant $tenant, User $user, string $documentId): string
    {
        $link = $this->links->currentForUser($tenant, $user);
        abort_if($link === null, 404);
        abort_unless($this->documents->document($link->employee_id, $documentId)->shared_with_employee, 404);

        return $link->employee_id;
    }
}
