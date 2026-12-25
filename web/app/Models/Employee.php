<?php

namespace App\Models;

use Database\Factories\EmployeeFactory;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\SoftDeletes;

#[Fillable([
    'tenant_id',
    'employee_number',
    'first_name',
    'last_name',
    'display_name',
    'email',
    'phone',
    'birth_date',
    'gender',
    'address',
    'profile_photo_path',
    'join_date',
    'status',
])]
class Employee extends Model
{
    /** @use HasFactory<EmployeeFactory> */
    use HasFactory, HasUuids, SoftDeletes;

    /**
     * @param  Builder<Employee>  $query
     */
    public function scopeMatchingIdentity(Builder $query, string $search): void
    {
        $term = '%'.str_replace(['%', '_'], ['\\%', '\\_'], trim($search)).'%';
        $query->where(fn (Builder $builder) => $builder
            ->where('employee_number', 'like', $term)
            ->orWhere('first_name', 'like', $term)
            ->orWhere('last_name', 'like', $term)
            ->orWhere('display_name', 'like', $term));
    }

    /**
     * @return HasMany<EmployeeAssignment, $this>
     */
    public function assignments(): HasMany
    {
        return $this->hasMany(EmployeeAssignment::class)->orderByDesc('effective_from');
    }

    /**
     * @return HasMany<EmploymentContract, $this>
     */
    public function contracts(): HasMany
    {
        return $this->hasMany(EmploymentContract::class)->orderByDesc('start_date');
    }

    /**
     * @return HasMany<EmployeeDocument, $this>
     */
    public function documents(): HasMany
    {
        return $this->hasMany(EmployeeDocument::class)->orderByDesc('created_at');
    }

    /**
     * @return HasMany<EmployeeChangeEvent, $this>
     */
    public function changeEvents(): HasMany
    {
        return $this->hasMany(EmployeeChangeEvent::class)->orderByDesc('created_at');
    }

    /**
     * @return HasMany<EmployeeInvitation, $this>
     */
    public function invitations(): HasMany
    {
        return $this->hasMany(EmployeeInvitation::class);
    }

    /**
     * @return HasMany<EmployeeUserLink, $this>
     */
    public function userLinks(): HasMany
    {
        return $this->hasMany(EmployeeUserLink::class);
    }

    /**
     * @return HasMany<EmployeeScheduleAssignment, $this>
     */
    public function scheduleAssignments(): HasMany
    {
        return $this->hasMany(EmployeeScheduleAssignment::class);
    }

    /**
     * Get the attributes that should be cast.
     *
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'birth_date' => 'date',
            'join_date' => 'date',
        ];
    }
}
