<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Attributes\Hidden;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;

/** A phone that receives push for one signed-in session. It belongs to a user, not to a tenant. */
#[Fillable(['user_id', 'personal_access_token_id', 'fid', 'fid_hash'])]
#[Hidden(['fid', 'fid_hash'])]
class PushDevice extends Model
{
    use HasUuids;

    /** @return array<string, string> */
    protected function casts(): array
    {
        return ['user_id' => 'integer', 'personal_access_token_id' => 'integer'];
    }
}
