<?php

namespace Tests\Feature;

use App\Models\Employee;
use App\Models\EmployeeInvitation;
use App\Models\EmployeeInvitationOutbox;
use App\Models\EmployeeUserLink;
use App\Models\Tenant;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Testing\TestResponse;
use Inertia\Testing\AssertableInertia;
use Tests\TestCase;

class PortalEmployeeInvitationTest extends TestCase
{
    use RefreshDatabase;

    private Tenant $tenant;

    private User $owner;

    private Employee $employee;

    protected function setUp(): void
    {
        parent::setUp();

        $this->withoutVite();
        config([
            'employee_invitations.digest_active_key_version' => 1,
            'employee_invitations.digest_keys' => [1 => 'test-invitation-digest-key-v1-material-32-bytes'],
            'employee_invitations.signing_active_key_version' => 1,
            'employee_invitations.signing_keys' => [1 => 'test-invitation-signing-key-v1-material-32-bytes'],
        ]);

        $this->tenant = Tenant::factory()->create();
        $this->owner = $this->member('owner');
        $this->employee = Employee::factory()->forTenant($this->tenant)->create(['email' => 'employee@example.test']);
    }

    public function test_owner_invites_resends_and_cancels_from_the_profile(): void
    {
        $this->actingAs($this->owner);
        $this->assertAccount('none', invite: true);

        $this->post($this->path('undangan'))->assertRedirect($this->path('profil'));
        $invitation = EmployeeInvitation::query()->sole();
        $this->assertAccount('invited', resend: true, cancel: true, delivery: 'waiting');
        EmployeeInvitationOutbox::query()->update(['status' => EmployeeInvitationOutbox::STATUS_FAILED]);
        $this->assertAccount('invited', resend: true, cancel: true, delivery: 'failed');

        $resend = $this->path("undangan/{$invitation->id}/kirim-ulang");
        $this->post($resend)->assertSessionHasErrors('invitation');
        $this->assertSame(1, $invitation->refresh()->token_version);
        $this->travel(61)->seconds();
        $this->post($resend)->assertRedirect($this->path('profil'))->assertSessionHasNoErrors();
        $this->assertSame(2, $invitation->refresh()->token_version);

        $this->delete($this->path("undangan/{$invitation->id}"))->assertRedirect($this->path('profil'));
        $this->assertSame(EmployeeInvitation::STATUS_CANCELLED, $invitation->refresh()->status);
        $this->assertAccount('none', invite: true);
    }

    public function test_expired_invitation_can_be_replaced_and_active_account_has_no_actions(): void
    {
        $this->actingAs($this->owner);
        $this->post($this->path('undangan'));
        $this->travel(73)->hours();
        $this->assertAccount('expired', invite: true);
        $this->post($this->path('undangan'))->assertSessionHasNoErrors();
        $this->assertAccount('invited', resend: true, cancel: true, delivery: 'waiting');

        EmployeeUserLink::factory()->create([
            'tenant_id' => $this->tenant->id,
            'employee_id' => $this->employee->id,
            'user_id' => User::factory(),
        ]);
        $this->assertAccount('active');
    }

    public function test_hr_sees_status_but_cannot_manage_invitations(): void
    {
        $this->actingAs($this->member('hr'));
        $this->assertAccount('none')
            ->assertInertia(fn (AssertableInertia $page) => $page
                ->where('account.blocker', 'Hanya owner yang dapat mengirim undangan.'));

        $this->post($this->path('undangan'))->assertForbidden();
        $this->assertSame(0, EmployeeInvitation::query()->count());
    }

    public function test_missing_email_inactive_employee_and_missing_keys_explain_why_inviting_is_unavailable(): void
    {
        $this->actingAs($this->owner);

        $this->employee->update(['email' => null]);
        $this->assertBlocker('Isi email karyawan');
        $this->post($this->path('undangan'))->assertSessionHasErrors('invitation');

        $this->employee->update(['email' => 'employee@example.test', 'status' => 'inactive']);
        $this->assertBlocker('Hanya karyawan aktif');

        $this->employee->update(['status' => 'active']);
        config(['employee_invitations.signing_keys' => []]);
        $this->assertBlocker('belum disiapkan di server');
        $this->assertSame(0, EmployeeInvitation::query()->count());
    }

    public function test_invitation_must_belong_to_the_employee_and_tenant_in_the_url(): void
    {
        $this->actingAs($this->owner);
        $this->post($this->path('undangan'));
        $invitation = EmployeeInvitation::query()->sole();
        $colleague = Employee::factory()->forTenant($this->tenant)->create();
        $foreign = Employee::factory()->forTenant(Tenant::factory()->create())->create(['email' => 'foreign@example.test']);

        $this->delete("/portal/karyawan/{$this->tenant->id}/{$colleague->id}/undangan/{$invitation->id}")->assertNotFound();
        $this->post("/portal/karyawan/{$this->tenant->id}/{$foreign->id}/undangan")->assertNotFound();
        $this->assertSame(EmployeeInvitation::STATUS_PENDING, $invitation->refresh()->status);
        $this->assertSame(1, EmployeeInvitation::query()->count());
    }

    private function assertAccount(
        string $status,
        bool $invite = false,
        bool $resend = false,
        bool $cancel = false,
        ?string $delivery = null,
    ): TestResponse {
        return $this->get($this->path('profil'))
            ->assertOk()
            ->assertInertia(fn (AssertableInertia $page) => $page
                ->where('account.status', $status)
                ->where('account.delivery', $delivery)
                ->where('account.invite_url', fn (?string $url): bool => ($url !== null) === $invite)
                ->where('account.resend_url', fn (?string $url): bool => ($url !== null) === $resend)
                ->where('account.cancel_url', fn (?string $url): bool => ($url !== null) === $cancel));
    }

    private function assertBlocker(string $text): void
    {
        $this->assertAccount('none')->assertInertia(fn (AssertableInertia $page) => $page
            ->where('account.blocker', fn (string $blocker): bool => str_contains($blocker, $text)));
    }

    private function member(string $role): User
    {
        $user = User::factory()->create();
        $user->tenants()->attach($this->tenant->id, ['role' => $role]);

        return $user;
    }

    private function path(string $suffix): string
    {
        return "/portal/karyawan/{$this->tenant->id}/{$this->employee->id}/{$suffix}";
    }
}
