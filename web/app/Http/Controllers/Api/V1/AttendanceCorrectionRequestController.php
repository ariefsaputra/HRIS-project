<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\AttendanceCorrectionDecisionRequest;
use App\Http\Requests\Api\V1\AttendanceCorrectionRequest as SubmitRequest;
use App\Http\Resources\Api\V1\AttendanceCorrectionRequestResource;
use App\Models\AttendanceCorrectionRequest;
use App\Models\User;
use App\Services\Attendance\AttendanceCorrectionRequestService;
use App\Tenancy\TenantContext;
use DateTimeImmutable;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;
use Illuminate\Support\Carbon;
use Illuminate\Validation\Rule;

class AttendanceCorrectionRequestController extends Controller
{
    public function __construct(
        private readonly AttendanceCorrectionRequestService $requests,
        private readonly TenantContext $tenantContext,
    ) {}

    public function index(Request $request): JsonResponse
    {
        $filters = $request->validate([
            ...$this->pageRules(),
            'status' => ['sometimes', Rule::in(AttendanceCorrectionRequest::STATUSES)],
            'employee_id' => ['sometimes', 'uuid'],
        ]);

        return $this->respond(AttendanceCorrectionRequestResource::collection(
            $this->requests->list($this->tenantContext->current(), $filters, (int) ($filters['per_page'] ?? 20)),
        ));
    }

    public function decide(AttendanceCorrectionDecisionRequest $request, string $correctionRequest): JsonResponse
    {
        return $this->respond(new AttendanceCorrectionRequestResource($this->requests->decide(
            $this->tenantContext->current(),
            $this->user($request),
            $correctionRequest,
            $request->validated('decision') === 'approve',
            $request->validated('reason'),
            Carbon::now('UTC')->toDateTimeImmutable(),
        )));
    }

    public function mine(Request $request): JsonResponse
    {
        $page = $request->validate($this->pageRules());

        return $this->respond(AttendanceCorrectionRequestResource::collection(
            $this->requests->mine($this->tenantContext->current(), $this->user($request), (int) ($page['per_page'] ?? 20)),
        ));
    }

    public function store(SubmitRequest $request, string $record): JsonResponse
    {
        return $this->respond(new AttendanceCorrectionRequestResource($this->requests->submit(
            $this->tenantContext->current(),
            $this->user($request),
            $record,
            new DateTimeImmutable($request->validated('clocked_out_at')),
            $request->validated('reason'),
            Carbon::now('UTC')->toDateTimeImmutable(),
        )), 201);
    }

    public function cancel(Request $request, string $correctionRequest): JsonResponse
    {
        return $this->respond(new AttendanceCorrectionRequestResource(
            $this->requests->cancel($this->tenantContext->current(), $this->user($request), $correctionRequest),
        ));
    }

    /**
     * @return array<string, array<int, string>>
     */
    private function pageRules(): array
    {
        return ['page' => ['sometimes', 'integer', 'min:1'], 'per_page' => ['sometimes', 'integer', 'between:1,100']];
    }

    private function respond(JsonResource $resource, int $status = 200): JsonResponse
    {
        return $resource->response()->setStatusCode($status)->header('Cache-Control', 'private, no-store');
    }

    private function user(Request $request): User
    {
        $user = $request->user();
        abort_unless($user instanceof User, 401);

        return $user;
    }
}
