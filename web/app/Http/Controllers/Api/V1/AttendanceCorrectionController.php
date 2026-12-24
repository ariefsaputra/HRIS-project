<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\AttendanceCorrectionRequest;
use App\Http\Resources\Api\V1\AttendanceCorrectionEventResource;
use App\Http\Resources\Api\V1\OwnerAttendanceReportResource;
use App\Models\User;
use App\Services\Attendance\AttendanceCorrectionService;
use App\Tenancy\TenantContext;
use DateTimeImmutable;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;

class AttendanceCorrectionController extends Controller
{
    public function __construct(
        private readonly AttendanceCorrectionService $corrections,
        private readonly TenantContext $tenantContext,
    ) {}

    public function index(Request $request, string $record): JsonResponse
    {
        $filters = $request->validate([
            'page' => ['sometimes', 'integer', 'min:1'],
            'per_page' => ['sometimes', 'integer', 'between:1,100'],
        ]);

        return AttendanceCorrectionEventResource::collection($this->corrections->history(
            $this->tenantContext->current(), $record, (int) ($filters['per_page'] ?? 20),
        ))->response()->header('Cache-Control', 'private, no-store');
    }

    public function store(AttendanceCorrectionRequest $request, string $record): JsonResponse
    {
        $actor = $request->user();
        abort_unless($actor instanceof User, 401);

        return (new OwnerAttendanceReportResource($this->corrections->correctClockOut(
            $this->tenantContext->current(),
            $actor,
            $record,
            new DateTimeImmutable($request->validated('clocked_out_at')),
            $request->validated('reason'),
            Carbon::now('UTC')->toDateTimeImmutable(),
        )))->response()->setStatusCode(200)->header('Cache-Control', 'private, no-store');
    }
}
