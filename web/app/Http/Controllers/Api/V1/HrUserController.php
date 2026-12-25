<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\InviteHrUserRequest;
use App\Http\Resources\Api\V1\HrInvitationResource;
use App\Http\Resources\Api\V1\HrUserResource;
use App\Models\User;
use App\Services\Authentication\HrUserService;
use App\Tenancy\TenantContext;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Http\Response;

class HrUserController extends Controller
{
    public function __construct(
        private readonly HrUserService $hrUsers,
        private readonly TenantContext $tenantContext,
    ) {}

    public function index(Request $request): AnonymousResourceCollection
    {
        $input = $request->validate(['per_page' => ['sometimes', 'integer', 'between:1,100']]);

        return HrUserResource::collection($this->hrUsers->users($this->tenantContext->current(), (int) ($input['per_page'] ?? 25)));
    }

    public function revoke(Request $request, string $user): Response
    {
        $this->hrUsers->revoke($this->tenantContext->current(), (int) $user, $this->actor($request));

        return response()->noContent();
    }

    public function invitations(): AnonymousResourceCollection
    {
        return HrInvitationResource::collection($this->hrUsers->pendingInvitations($this->tenantContext->current()));
    }

    public function invite(InviteHrUserRequest $request): JsonResponse
    {
        return (new HrInvitationResource($this->hrUsers->invite(
            $this->tenantContext->current(), $request->validated('email'), $this->actor($request),
        )))->response()->setStatusCode(Response::HTTP_CREATED);
    }

    public function resend(string $invitation): HrInvitationResource
    {
        return new HrInvitationResource($this->hrUsers->resend($this->tenantContext->current(), $invitation));
    }

    public function cancel(string $invitation): HrInvitationResource
    {
        return new HrInvitationResource($this->hrUsers->cancel($this->tenantContext->current(), $invitation));
    }

    private function actor(Request $request): User
    {
        $actor = $request->user();
        abort_unless($actor instanceof User, 401);

        return $actor;
    }
}
