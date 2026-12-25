<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\CompanyHolidayRequest;
use App\Models\CompanyHoliday;
use App\Models\User;
use App\Services\HrCore\CompanyHolidayService;
use App\Tenancy\TenantContext;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;

class CompanyHolidayController extends Controller
{
    public function __construct(
        private readonly CompanyHolidayService $holidays,
        private readonly TenantContext $tenantContext,
    ) {}

    public function index(Request $request): JsonResponse
    {
        $input = $request->validate(['year' => ['sometimes', 'integer', 'between:2000,2100']]);

        return $this->year((int) ($input['year'] ?? now()->year));
    }

    public function store(CompanyHolidayRequest $request): JsonResponse
    {
        $holidays = $request->validated('holidays');
        $this->holidays->save($this->tenantContext->current(), $this->user($request), $holidays);

        return $this->year((int) substr($holidays[0]['date'], 0, 4));
    }

    public function destroy(Request $request, string $holiday): Response
    {
        $this->holidays->delete($this->tenantContext->current(), $this->user($request), $holiday);

        return response()->noContent();
    }

    private function year(int $year): JsonResponse
    {
        return response()->json(['data' => $this->holidays->forYear($this->tenantContext->current(), $year)
            ->map(fn (CompanyHoliday $holiday): array => [
                'id' => $holiday->id, 'date' => $holiday->date->toDateString(), 'name' => $holiday->name,
            ])])->header('Cache-Control', 'private, no-store');
    }

    private function user(Request $request): User
    {
        $user = $request->user();
        abort_unless($user instanceof User, 401);

        return $user;
    }
}
