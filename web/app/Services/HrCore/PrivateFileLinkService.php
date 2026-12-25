<?php

namespace App\Services\HrCore;

use App\Models\Tenant;
use App\Models\User;
use App\Services\Authentication\EmployeeUserLinkService;
use App\Tenancy\TenantContext;
use Illuminate\Support\Facades\URL;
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
    ) {}

    /**
     * @return array{url: string, expires_at: string}
     */
    public function forOwnDocument(User $user, string $documentId): array
    {
        $tenant = $this->tenantContext->current();
        $this->sharedDocumentOwner($tenant, $user, $documentId);
        $expiresAt = now()->addSeconds(self::LIFETIME_SECONDS);

        return [
            // The path alone is signed so the link survives a TLS-terminating proxy.
            'url' => url(URL::temporarySignedRoute('employee-documents.open', $expiresAt, [
                'tenant' => $tenant->getKey(), 'user' => $user->getKey(), 'document' => $documentId,
            ], absolute: false)),
            'expires_at' => $expiresAt->toISOString(),
        ];
    }

    public function openOwnDocument(Tenant $tenant, User $user, string $documentId): StreamedResponse
    {
        abort_unless($user->isActive(), 404);
        $this->tenantContext->set($tenant);

        return $this->documents->download($this->sharedDocumentOwner($tenant, $user, $documentId), $documentId);
    }

    private function sharedDocumentOwner(Tenant $tenant, User $user, string $documentId): string
    {
        $link = $this->links->currentForUser($tenant, $user);
        abort_if($link === null, 404);
        abort_unless($this->documents->document($link->employee_id, $documentId)->shared_with_employee, 404);

        return $link->employee_id;
    }
}
