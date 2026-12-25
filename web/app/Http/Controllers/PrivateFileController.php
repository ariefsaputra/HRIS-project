<?php

namespace App\Http\Controllers;

use App\Models\Tenant;
use App\Models\User;
use App\Services\HrCore\PrivateFileLinkService;
use Symfony\Component\HttpFoundation\StreamedResponse;

class PrivateFileController extends Controller
{
    public function employeeDocument(Tenant $tenant, User $user, string $document, PrivateFileLinkService $links): StreamedResponse
    {
        return $links->openOwnDocument($tenant, $user, $document);
    }
}
