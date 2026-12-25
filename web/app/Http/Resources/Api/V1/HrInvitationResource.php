<?php

namespace App\Http\Resources\Api\V1;

use App\Models\HrInvitation;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class HrInvitationResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        /** @var HrInvitation $invitation */
        $invitation = $this->resource;

        return [
            'id' => (string) $invitation->getKey(),
            'email' => $invitation->email,
            'status' => $invitation->status === HrInvitation::STATUS_PENDING && ! $invitation->isOpen()
                ? 'expired'
                : $invitation->status,
            'email_sent' => $invitation->sent_at !== null,
            'expires_at' => $invitation->expires_at->toISOString(),
            'created_at' => $invitation->created_at?->toISOString(),
        ];
    }
}
