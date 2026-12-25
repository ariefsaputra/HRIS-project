<?php

namespace App\Services\Authentication;

use App\Jobs\SendHrInvitationEmail;
use App\Models\HrInvitation;
use App\Models\Tenant;
use App\Models\User;
use App\Notifications\HrInvitationNotification;
use Illuminate\Contracts\Pagination\LengthAwarePaginator;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Notification;
use Illuminate\Support\Str;

class HrUserService
{
    private const VALID_HOURS = 72;

    private const RESEND_SECONDS = 60;

    public function __construct(private readonly EmailOutboxQueue $queue) {}

    public function users(Tenant $tenant, int $perPage): LengthAwarePaginator
    {
        return $tenant->users()
            ->wherePivot('role', 'hr')
            ->wherePivot('status', 'active')
            ->orderBy('users.name')
            ->orderBy('users.id')
            ->paginate($perPage)
            ->withQueryString();
    }

    /**
     * @return Collection<int, HrInvitation>
     */
    public function pendingInvitations(Tenant $tenant): Collection
    {
        return HrInvitation::query()
            ->where('tenant_id', $tenant->getKey())
            ->where('status', HrInvitation::STATUS_PENDING)
            ->orderByDesc('created_at')
            ->get();
    }

    public function invite(Tenant $tenant, string $email, User $actor): HrInvitation
    {
        return DB::transaction(function () use ($tenant, $email, $actor): HrInvitation {
            $this->lockTenant($tenant);

            if ($this->memberExists($tenant, $email)) {
                throw new AccountManagementException(
                    'EMAIL_ALREADY_MEMBER', 409, 'This email already belongs to an account in this company.',
                );
            }

            $current = HrInvitation::query()
                ->where('tenant_id', $tenant->getKey())
                ->where('email', $email)
                ->where('status', HrInvitation::STATUS_PENDING)
                ->lockForUpdate()
                ->first();

            if ($current?->isOpen()) {
                throw new AccountManagementException(
                    'INVITATION_PENDING', 409, 'This email already has a pending invitation.',
                );
            }

            $current?->update(['status' => HrInvitation::STATUS_CANCELLED, 'cancelled_at' => now()]);

            $invitation = HrInvitation::query()->create([
                'tenant_id' => $tenant->getKey(),
                'email' => $email,
                'status' => HrInvitation::STATUS_PENDING,
                'expires_at' => now()->addHours(self::VALID_HOURS),
                'last_requested_at' => now(),
                'invited_by_user_id' => $actor->getKey(),
            ]);
            $this->queueEmail($invitation);

            return $invitation;
        });
    }

    public function resend(Tenant $tenant, string $invitationId): HrInvitation
    {
        return DB::transaction(function () use ($tenant, $invitationId): HrInvitation {
            $invitation = $this->lockPending($tenant, $invitationId);

            if ($invitation->last_requested_at->addSeconds(self::RESEND_SECONDS)->isFuture()) {
                throw new AccountManagementException(
                    'INVITATION_RESEND_COOLDOWN', 429, 'Wait a minute before sending this invitation again.',
                );
            }

            $invitation->update([
                'token_hash' => null,
                'sent_at' => null,
                'expires_at' => now()->addHours(self::VALID_HOURS),
                'last_requested_at' => now(),
            ]);
            $this->queueEmail($invitation);

            return $invitation;
        });
    }

    public function cancel(Tenant $tenant, string $invitationId): HrInvitation
    {
        return DB::transaction(function () use ($tenant, $invitationId): HrInvitation {
            $invitation = $this->lockPending($tenant, $invitationId);
            $invitation->update(['status' => HrInvitation::STATUS_CANCELLED, 'cancelled_at' => now(), 'token_hash' => null]);

            return $invitation;
        });
    }

    public function revoke(Tenant $tenant, int $userId, User $actor): void
    {
        $updated = DB::table('tenant_memberships')
            ->where('tenant_id', $tenant->getKey())
            ->where('user_id', $userId)
            ->where('role', 'hr')
            ->where('status', 'active')
            ->update([
                'status' => 'revoked',
                'revoked_at' => now(),
                'revoked_by_user_id' => $actor->getKey(),
                'updated_at' => now(),
            ]);

        if ($updated !== 1) {
            throw new AccountManagementException('HR_USER_NOT_FOUND', 404, 'HR user was not found.');
        }
    }

    public function deliver(string $invitationId): void
    {
        $token = Str::random(64);
        $invitation = DB::transaction(function () use ($invitationId, $token): ?HrInvitation {
            $invitation = HrInvitation::query()->with('tenant')->lockForUpdate()->find($invitationId);

            if ($invitation === null || ! $invitation->isOpen() || $invitation->sent_at !== null) {
                return null;
            }

            $invitation->update(['token_hash' => hash('sha256', $token)]);

            return $invitation;
        });

        if ($invitation === null) {
            return;
        }

        Notification::route('mail', $invitation->email)->notify(new HrInvitationNotification(
            $invitation->tenant->name,
            route('hr-invitation.show', ['invitation' => $invitation->id, 'token' => $token]),
            $invitation->expires_at,
        ));
        HrInvitation::query()->whereKey($invitation->id)->where('token_hash', hash('sha256', $token))
            ->update(['sent_at' => now()]);
    }

    public function findOpen(string $invitationId, string $token): ?HrInvitation
    {
        $invitation = HrInvitation::query()->with('tenant')->find($invitationId);

        return $invitation !== null && $this->matches($invitation, $token) ? $invitation : null;
    }

    public function hasAccount(HrInvitation $invitation): bool
    {
        return User::query()->where('email', $invitation->email)->whereNotNull('email_verified_at')->exists();
    }

    /**
     * Holding the emailed token proves control of the address. A verified
     * account must still confirm its own password; an unverified one never
     * proved the address, so its password is replaced.
     *
     * @return bool False when the existing account's password does not match.
     */
    public function accept(string $invitationId, string $token, ?string $name, string $password, AuthenticationService $authentication): bool
    {
        return DB::transaction(function () use ($invitationId, $token, $name, $password, $authentication): bool {
            $invitation = HrInvitation::query()->lockForUpdate()->find($invitationId);

            if ($invitation === null || ! $this->matches($invitation, $token)) {
                throw new AccountManagementException('INVITATION_INVALID', 410, 'Invitation is no longer valid.');
            }

            $user = User::query()->where('email', $invitation->email)->lockForUpdate()->first();

            if ($user?->hasVerifiedEmail()) {
                if ($authentication->userForCredentials($invitation->email, $password) === null) {
                    return false;
                }
            } else {
                if ($user !== null && ! $user->isActive()) {
                    return false;
                }

                $user ??= new User(['email' => $invitation->email]);
                $user->forceFill([
                    'name' => $name ?? $invitation->email,
                    'password' => $password,
                    'email_verified_at' => now(),
                ])->save();
            }

            $membership = DB::table('tenant_memberships')
                ->where('tenant_id', $invitation->tenant_id)
                ->where('user_id', $user->getKey())
                ->lockForUpdate()
                ->first();

            if ($membership !== null && $membership->status !== 'revoked') {
                throw new AccountManagementException(
                    'EMAIL_ALREADY_MEMBER', 409, 'This email already belongs to an account in this company.',
                );
            }

            DB::table('tenant_memberships')->updateOrInsert(
                ['tenant_id' => $invitation->tenant_id, 'user_id' => $user->getKey()],
                [
                    'role' => 'hr',
                    'status' => 'active',
                    'revoked_at' => null,
                    'revoked_by_user_id' => null,
                    'created_at' => $membership->created_at ?? now(),
                    'updated_at' => now(),
                ],
            );
            $invitation->update([
                'status' => HrInvitation::STATUS_ACCEPTED,
                'accepted_user_id' => $user->getKey(),
                'accepted_at' => now(),
                'token_hash' => null,
            ]);

            return true;
        });
    }

    private function matches(HrInvitation $invitation, string $token): bool
    {
        return $invitation->isOpen()
            && $invitation->token_hash !== null
            && hash_equals($invitation->token_hash, hash('sha256', $token));
    }

    private function memberExists(Tenant $tenant, string $email): bool
    {
        return DB::table('tenant_memberships')
            ->join('users', 'users.id', '=', 'tenant_memberships.user_id')
            ->where('tenant_memberships.tenant_id', $tenant->getKey())
            ->where('tenant_memberships.status', '!=', 'revoked')
            ->where('users.email', $email)
            ->exists();
    }

    private function lockTenant(Tenant $tenant): void
    {
        Tenant::query()->whereKey($tenant->getKey())->lockForUpdate()->firstOrFail();
    }

    private function lockPending(Tenant $tenant, string $invitationId): HrInvitation
    {
        $invitation = HrInvitation::query()
            ->where('tenant_id', $tenant->getKey())
            ->whereKey($invitationId)
            ->lockForUpdate()
            ->first();

        if ($invitation === null) {
            throw new AccountManagementException('INVITATION_NOT_FOUND', 404, 'Invitation was not found.');
        }

        if ($invitation->status !== HrInvitation::STATUS_PENDING) {
            throw new AccountManagementException('INVITATION_CLOSED', 409, 'Invitation is no longer pending.');
        }

        return $invitation;
    }

    private function queueEmail(HrInvitation $invitation): void
    {
        $this->queue->connection()->push(new SendHrInvitationEmail((string) $invitation->getKey()));
    }
}
