<?php

namespace App\Http\Resources\Api\V1;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class AttendanceCorrectionEventResource extends JsonResource
{
    /** @return array<string, mixed> */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'event_type' => $this->event_type,
            'actor_user_id' => $this->actor_user_id,
            'occurred_at' => $this->occurred_at->utc()->format('Y-m-d\TH:i:s.u\Z'),
            'reason' => $this->metadata['reason'] ?? null,
            'before' => $this->metadata['before'] ?? null,
            'after' => $this->metadata['after'] ?? null,
        ];
    }
}
