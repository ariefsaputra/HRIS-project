<?php

namespace App\Http\Controllers;

use App\Http\Controllers\Concerns\TranslatesServiceErrors;
use App\Http\Requests\Api\V1\EmployeeDocumentRequest;
use App\Http\Requests\Api\V1\EmploymentContractRequest;
use App\Http\Requests\Api\V1\ShareEmployeeDocumentRequest;
use App\Services\HrCore\EmployeeDocumentService;
use App\Services\HrCore\EmploymentContractService;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\StreamedResponse;

class PortalEmployeeFileController extends Controller
{
    use TranslatesServiceErrors;

    public function __construct(
        private readonly EmploymentContractService $contracts,
        private readonly EmployeeDocumentService $documents,
    ) {}

    public function storeContract(EmploymentContractRequest $request, string $tenant, string $employee): RedirectResponse
    {
        $this->translated(fn () => $this->contracts->create($employee, $request->validated(), $this->actorId($request)));

        return back();
    }

    public function updateContract(EmploymentContractRequest $request, string $tenant, string $employee, string $contract): RedirectResponse
    {
        $this->translated(fn () => $this->contracts->update($employee, $contract, $request->validated(), $this->actorId($request)));

        return back();
    }

    public function storeDocument(EmployeeDocumentRequest $request, string $tenant, string $employee): RedirectResponse
    {
        $this->documents->upload($employee, $request->validated(), $request->file('file'), $this->actorId($request));

        return back();
    }

    public function shareDocument(ShareEmployeeDocumentRequest $request, string $tenant, string $employee, string $document): RedirectResponse
    {
        $this->documents->share($employee, $document, $request->boolean('shared_with_employee'));

        return back();
    }

    public function archiveDocument(string $tenant, string $employee, string $document): RedirectResponse
    {
        $this->documents->archive($employee, $document);

        return back();
    }

    public function downloadDocument(string $tenant, string $employee, string $document): StreamedResponse
    {
        return $this->documents->download($employee, $document);
    }

    private function actorId(Request $request): string
    {
        return (string) $request->user()->getAuthIdentifier();
    }
}
