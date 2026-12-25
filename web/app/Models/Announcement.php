<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

#[Fillable([
    'tenant_id', 'type', 'title', 'body', 'location', 'audience', 'starts_at', 'ends_at', 'timezone',
    'remind_at', 'reminded_at', 'created_by_user_id', 'cancelled_by_user_id', 'cancelled_at',
])]
class Announcement extends Model
{
    use HasUuids;

    public const TYPES = ['announcement', 'reminder', 'meeting', 'visit', 'other'];

    public const AUDIENCE_ALL = 'all';

    public const AUDIENCE_SELECTED = 'selected';

    /** How long before the start a reminder may be sent, in minutes. */
    public const REMINDER_MINUTES = [15, 30, 60, 180, 1440];

    public function hasStarted(): bool
    {
        return $this->starts_at !== null && $this->starts_at->isPast();
    }

    /** @return HasMany<AnnouncementRecipient, $this> */
    public function recipients(): HasMany
    {
        return $this->hasMany(AnnouncementRecipient::class);
    }

    /** @return BelongsTo<User, $this> */
    public function createdBy(): BelongsTo
    {
        return $this->belongsTo(User::class, 'created_by_user_id');
    }

    /** @return array<string, string> */
    protected function casts(): array
    {
        return [
            'starts_at' => 'immutable_datetime', 'ends_at' => 'immutable_datetime',
            'remind_at' => 'immutable_datetime', 'reminded_at' => 'immutable_datetime',
            'cancelled_at' => 'immutable_datetime',
        ];
    }
}
