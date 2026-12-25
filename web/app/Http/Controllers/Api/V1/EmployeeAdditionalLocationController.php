<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\EmployeeAdditionalLocationRequest;
use App\Http\Resources\Api\V1\EmployeeAdditionalLocationResource;
use App\Services\Attendance\AdditionalLocationAssignmentService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;

class EmployeeAdditionalLocationController extends Controller
{
    public function __construct(private readonly AdditionalLocationAssignmentService $service) {}

    public function index(Request $request, string $employee): JsonResponse
    {
        return EmployeeAdditionalLocationResource::collection($this->service->list($employee))
            ->response($request)->header('Cache-Control', 'private, no-store');
    }

    public function store(EmployeeAdditionalLocationRequest $request, string $employee): JsonResponse
    {
        return (new EmployeeAdditionalLocationResource($this->service->create(
            $employee,
            $request->validated(),
            (int) $request->user()->getAuthIdentifier(),
        )))->response($request)->setStatusCode(201)->header('Cache-Control', 'private, no-store');
    }

    public function destroy(Request $request, string $employee, string $assignment): Response
    {
        $this->service->archive($employee, $assignment, (int) $request->user()->getAuthIdentifier());

        return response()->noContent();
    }
}
