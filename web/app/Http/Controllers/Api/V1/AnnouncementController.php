<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\AnnouncementRequest;
use App\Http\Resources\Api\V1\AnnouncementResource;
use App\Http\Resources\Api\V1\EmployeeAnnouncementResource;
use App\Models\Announcement;
use App\Models\User;
use App\Services\AnnouncementService;
use App\Tenancy\TenantContext;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;
use Illuminate\Validation\Rule;

class AnnouncementController extends Controller
{
    public function __construct(
        private readonly AnnouncementService $announcements,
        private readonly TenantContext $tenantContext,
    ) {}

    public function index(Request $request): JsonResponse
    {
        $filters = $request->validate([
            ...$this->pageRules(),
            'type' => ['sometimes', Rule::in(Announcement::TYPES)],
            'search' => ['sometimes', 'string', 'max:255'],
        ]);

        return $this->respond(AnnouncementResource::collection(
            $this->announcements->list($this->tenantContext->current(), $filters, (int) ($filters['per_page'] ?? 20)),
        ));
    }

    public function store(AnnouncementRequest $request): JsonResponse
    {
        return $this->respond(new AnnouncementResource($this->announcements->send(
            $this->tenantContext->current(), $this->user($request), $request->validated(),
        )), 201);
    }

    public function show(string $announcement): JsonResponse
    {
        return $this->respond(new AnnouncementResource(
            $this->announcements->find($this->tenantContext->current(), $announcement),
        ));
    }

    public function cancel(Request $request, string $announcement): JsonResponse
    {
        return $this->respond(new AnnouncementResource($this->announcements->cancel(
            $this->tenantContext->current(), $this->user($request), $announcement,
        )));
    }

    public function mine(Request $request): JsonResponse
    {
        $filters = $request->validate([...$this->pageRules(), 'upcoming' => ['sometimes', 'boolean']]);

        return $this->respond(EmployeeAnnouncementResource::collection($this->announcements->mine(
            $this->tenantContext->current(), $this->user($request),
            (bool) ($filters['upcoming'] ?? false), (int) ($filters['per_page'] ?? 20),
        )));
    }

    public function read(Request $request, string $announcement): JsonResponse
    {
        return $this->respond(new EmployeeAnnouncementResource($this->announcements->read(
            $this->tenantContext->current(), $this->user($request), $announcement,
        )));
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
