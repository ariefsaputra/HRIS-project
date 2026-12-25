<?php

namespace App\Http\Resources\Api\V1;

use App\Models\AnnouncementRecipient;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * What a recipient may see: no audience, other recipients, or read counts.
 *
 * @mixin AnnouncementRecipient
 */
class EmployeeAnnouncementResource extends JsonResource
{
    /** @return array<string, mixed> */
    public function toArray(Request $request): array
    {
        $announcement = $this->announcement;

        return [
            'id' => $announcement->id, 'type' => $announcement->type, 'title' => $announcement->title,
            'body' => $announcement->body, 'location' => $announcement->location,
            'starts_at' => $announcement->starts_at, 'ends_at' => $announcement->ends_at,
            'timezone' => $announcement->timezone, 'remind_at' => $announcement->remind_at, 'sender_name' => $announcement->createdBy?->name,
            'cancelled_at' => $announcement->cancelled_at, 'created_at' => $announcement->created_at,
            'read_at' => $this->read_at,
        ];
    }
}
