<?php

namespace App\Http\Resources\Api\V1;

use App\Models\Announcement;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin Announcement */
class AnnouncementResource extends JsonResource
{
    /** @return array<string, mixed> */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id, 'type' => $this->type, 'title' => $this->title, 'body' => $this->body,
            'location' => $this->location, 'starts_at' => $this->starts_at, 'ends_at' => $this->ends_at,
            'timezone' => $this->timezone, 'sender_name' => $this->createdBy?->name,
            'audience' => $this->audience, 'remind_at' => $this->remind_at, 'reminded_at' => $this->reminded_at,
            'recipient_count' => $this->recipients_count, 'read_count' => $this->read_count,
            'cancelled_at' => $this->cancelled_at, 'created_at' => $this->created_at,
        ];
    }
}
