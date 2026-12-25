<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\AttendanceSummaryRequest;
use App\Models\AttendanceRecord;
use App\Models\User;
use App\Services\Attendance\AttendanceSummaryService;
use App\Tenancy\TenantContext;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;
use Illuminate\Support\Facades\Gate;

class AttendanceSummaryController extends Controller
{
    public function __construct(
        private readonly AttendanceSummaryService $summaries,
        private readonly TenantContext $tenantContext,
    ) {}

    public function index(AttendanceSummaryRequest $request): JsonResponse
    {
        Gate::authorize('viewAny', AttendanceRecord::class);

        return JsonResource::collection($this->summaries->forTenant($this->tenantContext->current(), $request->validated()))
            ->response()->header('Cache-Control', 'private, no-store');
    }

    public function mine(Request $request): JsonResponse
    {
        $input = $request->validate(['month' => ['sometimes', 'date_format:Y-m', 'after_or_equal:2000-01', 'before_or_equal:2100-12']]);
        $user = $request->user();
        abort_unless($user instanceof User, 401);

        return response()->json(['data' => $this->summaries->mine($this->tenantContext->current(), $user, $input['month'] ?? null)])
            ->header('Cache-Control', 'private, no-store');
    }
}
