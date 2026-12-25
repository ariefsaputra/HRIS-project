<?php

namespace Tests\Feature;

use App\Models\EmailOutbox;
use App\Models\Employee;
use App\Models\EmployeeInvitation;
use App\Models\EmployeeUserLink;
use App\Models\Tenant;
use App\Models\User;
use App\Notifications\EmployeeInvitationNotification;
use App\Services\Authentication\EmployeeInvitationCapability;
use App\Services\Authentication\EmployeeInvitationDelivery;
use App\Services\Authentication\EmployeeInvitationService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Notifications\AnonymousNotifiable;
use Illuminate\Support\Facades\Notification;
use Tests\TestCase;

class EmployeeActivationPageTest extends TestCase
{
    use RefreshDatabase;

    private const PASSWORD = 'employee-password-2026';

    private Tenant $tenant;

    private User $owner;

    private Employee $employee;

    private EmployeeInvitation $invitation;

    protected function setUp(): void
    {
        parent::setUp();

        config([
            'employee_invitations.digest_active_key_version' => 1,
            'employee_invitations.digest_keys' => [1 => 'test-invitation-digest-key-v1-material-32-bytes'],
            'employee_invitations.signing_active_key_version' => 1,
            'employee_invitations.signing_keys' => [1 => 'test-invitation-signing-key-v1-material-32-bytes'],
            'employee_invitations.link_base_url' => null,
            'email_outbox.active_key_version' => 1,
            'email_outbox.keys' => [1 => 'test-email-outbox-idempotency-key-v1-material'],
        ]);

        Notification::fake();
        $this->tenant = Tenant::factory()->create();
        $this->owner = User::factory()->create();
        $this->owner->tenants()->attach($this->tenant->getKey(), ['role' => 'owner']);
        $this->employee = Employee::factory()->forTenant($this->tenant)->create(['email' => 'employee@example.test']);
        $this->invitation = app(EmployeeInvitationService::class)
            ->create($this->tenant, (string) $this->employee->getKey(), $this->owner);
    }

    public function test_the_emailed_link_opens_the_page_without_revealing_the_recipient(): void
    {
        app(EmployeeInvitationDelivery::class)->send($this->invitation, 'employee@example.test');

        $url = null;
        Notification::assertSentOnDemand(
            EmployeeInvitationNotification::class,
            function (EmployeeInvitationNotification $notification, array $channels, AnonymousNotifiable $notifiable) use (&$url): bool {
                $url = $notification->toMail($notifiable)->actionUrl;

                return true;
            },
        );

        $this->get($url)
            ->assertOk()
            ->assertSee('Buat akun')
            ->assertSee('Aktifkan akun')
            ->assertDontSee('employee@example.test')
            ->assertHeader('Referrer-Policy', 'same-origin');
    }

    public function test_new_employee_registers_verifies_and_activates(): void
    {
        $this->post($this->url('register'), $this->registration())
            ->assertRedirect($this->url())
            ->assertSessionHas('registered');
        $this->get($this->url())->assertOk()->assertSee('Periksa email Anda')->assertDontSee('1. Buat akun');

        $user = User::query()->where('email', 'employee@example.test')->sole();
        $this->assertNull($user->email_verified_at);
        $this->assertSame(0, EmployeeUserLink::query()->count());

        $user->forceFill(['email_verified_at' => now()])->save();
        $this->post($this->url('activate'), ['email' => ' Employee@Example.test ', 'password' => self::PASSWORD])
            ->assertRedirect($this->url())
            ->assertSessionHasNoErrors();

        $this->assertGuest();
        $this->assertDatabaseHas('tenant_memberships', [
            'tenant_id' => $this->tenant->getKey(),
            'user_id' => $user->getKey(),
            'role' => 'employee',
            'status' => 'active',
        ]);
        $this->assertSame(1, EmployeeUserLink::query()->count());
        $this->get($this->url())->assertOk()->assertSee('Akun Anda sudah aktif');
    }

    public function test_unverified_account_gets_one_new_verification_email_and_no_access(): void
    {
        $user = User::factory()->unverified()->create(['email' => 'employee@example.test', 'password' => self::PASSWORD]);

        foreach (range(1, 2) as $attempt) {
            $this->post($this->url('activate'), ['email' => $user->email, 'password' => self::PASSWORD])
                ->assertRedirect($this->url())
                ->assertSessionHasErrorsIn('activate', 'email');
        }

        $this->assertSame(1, EmailOutbox::query()->where('user_id', $user->getKey())->count());
        $this->assertSame(0, EmployeeUserLink::query()->count());
    }

    public function test_wrong_password_disabled_account_and_other_email_cannot_activate(): void
    {
        $user = User::factory()->create(['email' => 'employee@example.test', 'password' => self::PASSWORD]);
        $other = User::factory()->create(['email' => 'other@example.test', 'password' => self::PASSWORD]);
        $wrong = 'Email atau kata sandi tidak sesuai.';

        $this->post($this->url('activate'), ['email' => 'employee@example.test', 'password' => 'wrong-password'])
            ->assertSessionHasErrorsIn('activate', ['email' => $wrong]);
        $this->post($this->url('activate'), ['email' => 'unknown@example.test', 'password' => self::PASSWORD])
            ->assertSessionHasErrorsIn('activate', ['email' => $wrong]);
        $this->post($this->url('activate'), ['email' => $other->email, 'password' => self::PASSWORD])
            ->assertSessionHasErrorsIn('activate', 'email');
        $user->forceFill(['account_status' => User::ACCOUNT_STATUS_DISABLED])->save();
        $this->post($this->url('activate'), ['email' => $user->email, 'password' => self::PASSWORD])
            ->assertSessionHasErrorsIn('activate', ['email' => $wrong]);

        $this->assertSame(0, EmployeeUserLink::query()->count());
        $this->assertSame(EmployeeInvitation::STATUS_PENDING, $this->invitation->refresh()->status);
    }

    public function test_registration_errors_are_shown_in_indonesian(): void
    {
        $this->from($this->url())
            ->post($this->url('register'), ['name' => '', 'password' => 'short', 'password_confirmation' => 'other'])
            ->assertRedirect($this->url());

        $this->get($this->url())
            ->assertSee('Isi nama lengkap Anda')
            ->assertSee('Kata sandi minimal 12 karakter.');
        $this->assertSame(1, User::query()->count());
    }

    public function test_changed_replaced_expired_and_cancelled_links_look_the_same_and_do_nothing(): void
    {
        $valid = $this->url();
        $tampered = str_replace('token_version=1', 'token_version=2', $valid);
        $this->assertUnavailable($tampered);
        $this->assertUnavailable(strtok($valid, '?'));
        $this->post(str_replace('token_version=1', 'token_version=2', $this->url('register')), $this->registration())
            ->assertRedirect($tampered);

        $this->travel(2)->minutes();
        app(EmployeeInvitationService::class)->resend($this->tenant, (string) $this->invitation->getKey(), $this->owner);
        $this->assertUnavailable($valid);

        $current = $this->url();
        $this->get($current)->assertOk();
        $this->travel(73)->hours();
        $this->assertUnavailable($current);
        $this->travelBack();

        app(EmployeeInvitationService::class)->cancel($this->tenant, (string) $this->invitation->getKey(), $this->owner);
        $this->assertUnavailable($current);
        $this->assertSame(1, User::query()->count());
    }

    private function assertUnavailable(string $url): void
    {
        $this->get($url)->assertGone()->assertSee('Undangan tidak berlaku')->assertDontSee('<form', false);
    }

    /** @return array<string, string> */
    private function registration(): array
    {
        return [
            'name' => 'Karyawan Uji',
            'password' => self::PASSWORD,
            'password_confirmation' => self::PASSWORD,
        ];
    }

    private function url(string $action = 'show'): string
    {
        return route('employee-activation.'.$action, [
            'invitation' => $this->invitation->getKey(),
            ...app(EmployeeInvitationCapability::class)->issue($this->invitation->fresh()),
        ]);
    }
}
