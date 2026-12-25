<?php

namespace App\Services\Authentication;

use App\Models\Employee;
use App\Models\EmployeeUserLink;
use App\Models\Tenant;
use App\Models\User;
use Illuminate\Support\Facades\DB;

class EmployeeUserLinkService
{
    public function activeForEmployee(Tenant $tenant, string $employeeId, bool $lock = false): ?EmployeeUserLink
    {
        $query = EmployeeUserLink::query()
            ->where('tenant_id', $tenant->getKey())
            ->where('employee_id', $employeeId)
            ->whereNull('revoked_at')
            ->whereNull('effective_to');

        if ($lock) {
            $query->lockForUpdate();
        }

        return $query->first();
    }

    public function activeForUser(Tenant $tenant, User $user, bool $lock = false): ?EmployeeUserLink
    {
        $query = EmployeeUserLink::query()
            ->where('tenant_id', $tenant->getKey())
            ->where('user_id', $user->getKey())
            ->whereNull('revoked_at')
            ->whereNull('effective_to');

        if ($lock) {
            $query->lockForUpdate();
        }

        return $query->first();
    }

    public function currentForUser(Tenant $tenant, User $user): ?EmployeeUserLink
    {
        $membership = DB::table('tenant_memberships')
            ->where('tenant_id', $tenant->getKey())
            ->where('user_id', $user->getKey())
            ->where('status', 'active')
            ->where('role', 'employee')
            ->exists();

        if (! $membership) {
            return null;
        }

        return $this->activeForUser($tenant, $user);
    }

    /**
     * Whether the linked account may currently enter this company. Suspension
     * is kept on the membership, so accounts used in other companies stay usable.
     */
    public function isSuspended(EmployeeUserLink $link): bool
    {
        return DB::table('tenant_memberships')
            ->where('tenant_id', $link->tenant_id)
            ->where('user_id', $link->user_id)
            ->where('status', 'suspended')
            ->exists();
    }

    public function suspend(Tenant $tenant, string $employeeId, User $actor, string $reason): EmployeeUserLink
    {
        return $this->switchAccess($tenant, $employeeId, $actor, 'active', 'suspended', 'account_suspended', trim($reason));
    }

    public function restore(Tenant $tenant, string $employeeId, User $actor): EmployeeUserLink
    {
        return $this->switchAccess($tenant, $employeeId, $actor, 'suspended', 'active', 'account_restored', null);
    }

    private function switchAccess(
        Tenant $tenant,
        string $employeeId,
        User $actor,
        string $from,
        string $to,
        string $event,
        ?string $reason,
    ): EmployeeUserLink {
        return DB::transaction(function () use ($tenant, $employeeId, $actor, $from, $to, $event, $reason): EmployeeUserLink {
            $employee = Employee::withTrashed()
                ->where('tenant_id', $tenant->getKey())
                ->whereKey($employeeId)
                ->lockForUpdate()
                ->first();
            $link = $employee === null ? null : $this->activeForEmployee($tenant, $employeeId, true);

            if ($link === null) {
                throw new AccountManagementException('EMPLOYEE_NOT_LINKED', 404, 'This employee has no linked account.');
            }

            $updated = DB::table('tenant_memberships')
                ->where('tenant_id', $tenant->getKey())
                ->where('user_id', $link->user_id)
                ->where('role', 'employee')
                ->where('status', $from)
                ->update(['status' => $to, 'updated_at' => now()]);

            if ($updated !== 1) {
                throw new AccountManagementException(
                    $to === 'suspended' ? 'ACCOUNT_ALREADY_SUSPENDED' : 'ACCOUNT_NOT_SUSPENDED',
                    409,
                    $to === 'suspended' ? 'This account is already suspended.' : 'This account is not suspended.',
                );
            }

            app(EmployeeInvitationOutboxWriter::class)->record(
                $employee,
                null,
                $actor,
                $event,
                $reason === null ? null : ['reason' => $reason],
            );

            return $link;
        });
    }

    public function revoke(Tenant $tenant, string $linkId, User $actor, string $reason): EmployeeUserLink
    {
        return DB::transaction(function () use ($tenant, $linkId, $actor, $reason): EmployeeUserLink {
            $candidate = EmployeeUserLink::query()
                ->where('tenant_id', $tenant->getKey())
                ->whereKey($linkId)
                ->first();

            if ($candidate === null) {
                throw new EmployeeInvitationException(
                    'EMPLOYEE_NOT_LINKED',
                    404,
                    'Employee account link was not found.',
                );
            }

            $employee = Employee::withTrashed()
                ->where('tenant_id', $tenant->getKey())
                ->whereKey($candidate->employee_id)
                ->lockForUpdate()
                ->first();

            if ($employee === null) {
                throw new EmployeeInvitationException(
                    'EMPLOYEE_NOT_LINKED',
                    404,
                    'Employee account link was not found.',
                );
            }

            User::query()->whereKey($candidate->user_id)->lockForUpdate()->firstOrFail();

            $membership = DB::table('tenant_memberships')
                ->where('tenant_id', $tenant->getKey())
                ->where('user_id', $candidate->user_id)
                ->lockForUpdate()
                ->first();
            $link = EmployeeUserLink::query()
                ->where('tenant_id', $tenant->getKey())
                ->whereKey($candidate->getKey())
                ->lockForUpdate()
                ->firstOrFail();

            if (! $link->isActive() || $membership === null || $membership->role !== 'employee') {
                throw new EmployeeInvitationException(
                    'EMPLOYEE_NOT_LINKED',
                    409,
                    'Employee account link is not active.',
                );
            }

            $revokedAt = now();
            $link->forceFill([
                'effective_to' => $revokedAt->toDateString(),
                'revoked_at' => $revokedAt,
            ])->save();

            DB::table('tenant_memberships')
                ->where('tenant_id', $tenant->getKey())
                ->where('user_id', $candidate->user_id)
                ->update([
                    'status' => 'revoked',
                    'revoked_at' => $revokedAt,
                    'revoked_by_user_id' => $actor->getKey(),
                    'updated_at' => $revokedAt,
                ]);

            app(EmployeeInvitationOutboxWriter::class)->record(
                $employee,
                null,
                $actor,
                'account_link_revoked',
                ['reason' => trim($reason)],
            );

            return $link->refresh();
        });
    }
}
