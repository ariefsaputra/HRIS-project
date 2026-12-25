<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\EmployeePayrollProfileRequest;
use App\Http\Requests\Api\V1\StatutoryPayrollSettingRequest;
use App\Http\Resources\Api\V1\EmployeePayrollProfileResource;
use App\Http\Resources\Api\V1\StatutoryPayrollSettingResource;
use App\Models\User;
use App\Services\Payroll\StatutoryPayrollSettingService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class StatutoryPayrollController extends Controller
{
    public function __construct(private readonly StatutoryPayrollSettingService $service) {}

    public function index(Request $request): JsonResponse
    {
        return StatutoryPayrollSettingResource::collection($this->service->history((int) $request->query('per_page', 15)))
            ->response()->header('Cache-Control', 'private, no-store');
    }

    public function store(StatutoryPayrollSettingRequest $request): JsonResponse
    {
        return (new StatutoryPayrollSettingResource($this->service->create($this->actor($request), $request->validated())))
            ->response()->setStatusCode(201)->header('Cache-Control', 'private, no-store');
    }

    public function showProfile(string $employee): JsonResponse
    {
        $profile = $this->service->profile($employee);

        return response()->json(['data' => $profile === null ? null : new EmployeePayrollProfileResource($profile)])
            ->header('Cache-Control', 'private, no-store');
    }

    public function saveProfile(EmployeePayrollProfileRequest $request, string $employee): JsonResponse
    {
        return (new EmployeePayrollProfileResource($this->service->saveProfile($this->actor($request), $employee, $request->validated())))
            ->response()->setStatusCode(200)->header('Cache-Control', 'private, no-store');
    }

    private function actor(Request $request): User
    {
        $actor = $request->user();
        abort_unless($actor instanceof User, 401);

        return $actor;
    }
}
