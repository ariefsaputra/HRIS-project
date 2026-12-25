<?php

namespace App\Http\Controllers;

use App\Models\Tenant;
use App\Models\User;
use App\Services\HrCore\PrivateFileLinkService;
use Symfony\Component\HttpFoundation\Response;
use Symfony\Component\HttpFoundation\StreamedResponse;

class PrivateFileController extends Controller
{
    public function employeeDocument(Tenant $tenant, User $user, string $document, PrivateFileLinkService $links): StreamedResponse
    {
        return $links->openOwnDocument($tenant, $user, $document);
    }

    public function employeePayslip(Tenant $tenant, User $user, string $payslip, PrivateFileLinkService $links): Response
    {
        return $links->openOwnPayslip($tenant, $user, $payslip);
    }

    public function managedDocument(Tenant $tenant, User $user, string $employee, string $document, PrivateFileLinkService $links): StreamedResponse
    {
        return $links->openManagedDocument($tenant, $user, $employee, $document);
    }
}
