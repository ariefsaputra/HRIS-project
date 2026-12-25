<?php

namespace Tests\Feature;

use App\Jobs\SendOperationalNotificationEmail;
use App\Models\Announcement;
use App\Models\CompanyProfile;
use App\Models\Employee;
use App\Models\EmployeeUserLink;
use App\Models\OperationalNotification;
use App\Models\Tenant;
use App\Models\User;
use App\Notifications\OperationalNotificationMail;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Notification;
use Inertia\Testing\AssertableInertia as Assert;
use Tests\TestCase;

class AnnouncementTest extends TestCase
{
    use RefreshDatabase;

    private Tenant $tenant;

    private User $owner;

    private User $hr;

    private Employee $ayu;

    private User $ayuUser;

    private Employee $budi;

    private User $budiUser;

    private Employee $withoutAccount;

    protected function setUp(): void
    {
        parent::setUp();
        $this->withoutVite();
        Carbon::setTestNow('2027-01-04 02:00:00');
        [$this->tenant, $this->owner] = $this->company();
        $this->hr = $this->member($this->tenant, 'hr');
        [$this->ayu, $this->ayuUser] = $this->employee($this->tenant, 'Ayu');
        [$this->budi, $this->budiUser] = $this->employee($this->tenant, 'Budi');
        $this->withoutAccount = Employee::factory()->forTenant($this->tenant)->create(['first_name' => 'Citra', 'status' => 'active']);
        Employee::factory()->forTenant($this->tenant)->create(['first_name' => 'Dodi', 'status' => 'resigned']);
    }

    public function test_hr_broadcasts_to_every_active_employee_and_the_employee_reads_it(): void
    {
        $id = $this->api($this->hr)->postJson('/api/v1/announcements', $this->message(['audience' => 'all']))
            ->assertCreated()
            ->assertHeader('Cache-Control', 'no-store, private')
            ->assertJsonPath('data.recipient_count', 3)
            ->assertJsonPath('data.read_count', 0)
            ->assertJsonPath('data.starts_at', '2027-01-05T02:00:00.000000Z')
            ->assertJsonPath('data.sender_name', $this->hr->name)
            ->json('data.id');

        // Citra has no account yet: still a recipient, but nothing to notify.
        $this->assertSame(2, OperationalNotification::query()->where('subject_id', $id)->count());
        $this->assertSame(2, DB::table('jobs')->where('queue', 'email-outbox')->count());

        $inbox = $this->api($this->ayuUser)->getJson('/api/v1/notifications')->assertOk()->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.event_type', 'announcement_published')
            ->assertJsonPath('data.0.details.title', 'Rapat bulanan');
        $this->assertNull($inbox->json('data.0.read_at'));

        $mine = $this->api($this->ayuUser)->getJson('/api/v1/me/announcements')->assertOk()->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.id', $id)->assertJsonPath('data.0.read_at', null)
            ->assertJsonPath('data.0.location', 'Ruang Mawar');
        foreach (['audience', 'recipient_count', 'read_count'] as $hidden) {
            $this->assertArrayNotHasKey($hidden, $mine->json('data.0'));
        }

        $first = $this->api($this->ayuUser)->patchJson("/api/v1/me/announcements/{$id}/read")->assertOk()
            ->assertJsonPath('data.body', 'Bahas target.')->json('data.read_at');
        $this->assertNotNull($first);
        Carbon::setTestNow('2027-01-04 02:05:00');
        $this->api($this->ayuUser)->patchJson("/api/v1/me/announcements/{$id}/read")->assertJsonPath('data.read_at', $first);
        $this->assertNotNull($this->api($this->ayuUser)->getJson('/api/v1/notifications')->json('data.0.read_at'));
        $this->assertNull($this->api($this->budiUser)->getJson('/api/v1/notifications')->json('data.0.read_at'));
        $this->api($this->owner)->getJson("/api/v1/announcements/{$id}")->assertJsonPath('data.read_count', 1);
    }

    public function test_selected_recipients_only_and_the_generic_email_is_delivered(): void
    {
        Notification::fake();
        $id = $this->send(['employee_ids' => [$this->ayu->id]]);

        $this->api($this->budiUser)->getJson('/api/v1/me/announcements')->assertOk()->assertJsonCount(0, 'data');
        $this->api($this->budiUser)->getJson('/api/v1/notifications')->assertJsonCount(0, 'data');
        $this->api($this->budiUser)->patchJson("/api/v1/me/announcements/{$id}/read")->assertNotFound();

        $this->assertSame(0, Artisan::call('queue:work', ['connection' => 'email-outbox', '--once' => true, '--timeout' => 45]));
        Notification::assertSentTo($this->ayuUser, OperationalNotificationMail::class);
        Notification::assertNotSentTo($this->budiUser, OperationalNotificationMail::class);
        $this->assertSame('sent', OperationalNotification::query()->sole()->email_status);
        $this->assertSame(0, DB::table('jobs')->where('payload', 'like', '%'.class_basename(SendOperationalNotificationEmail::class).'%')->count());
    }

    public function test_the_upcoming_filter_returns_events_that_have_not_started(): void
    {
        $soon = $this->api($this->hr)->postJson('/api/v1/announcements', $this->message(['starts_at' => '2027-01-04T10:00']))->json('data.id');
        $later = $this->api($this->hr)->postJson('/api/v1/announcements', $this->message(['remind_minutes_before' => 60]))->json('data.id');
        $this->api($this->hr)->postJson('/api/v1/announcements', $this->message(['type' => 'announcement', 'starts_at' => null]))->assertCreated();
        $this->api($this->hr)->postJson("/api/v1/announcements/{$later}/cancel")->assertOk();

        $this->api($this->ayuUser)->getJson('/api/v1/me/announcements')->assertJsonCount(3, 'data');
        $upcoming = $this->api($this->ayuUser)->getJson('/api/v1/me/announcements?upcoming=1')->assertOk()->assertJsonCount(2, 'data');
        $this->assertEqualsCanonicalizing([$soon, $later], $upcoming->json('data.*.id'));
        $this->api($this->budiUser)->getJson('/api/v1/me/announcements?upcoming=1')->assertJsonCount(0, 'data');

        Carbon::setTestNow('2027-01-04 23:00:00');
        $this->api($this->ayuUser)->getJson('/api/v1/me/announcements?upcoming=1')->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.id', $later)
            ->assertJsonPath('data.0.remind_at', '2027-01-05T01:00:00.000000Z');
        $this->assertNotNull($this->api($this->ayuUser)->getJson('/api/v1/me/announcements?upcoming=1')->json('data.0.cancelled_at'));
    }

    public function test_companies_and_employees_cannot_reach_each_others_messages(): void
    {
        [$otherTenant, $otherOwner] = $this->company();
        [$otherEmployee, $otherUser] = $this->employee($otherTenant, 'Eka');
        $id = $this->send(['audience' => 'all']);

        $this->assertDatabaseMissing('announcement_recipients', ['employee_id' => $otherEmployee->id]);
        $this->api($otherOwner, $otherTenant)->getJson('/api/v1/announcements')->assertOk()->assertJsonCount(0, 'data');
        $this->api($otherOwner, $otherTenant)->getJson("/api/v1/announcements/{$id}")->assertNotFound();
        $this->api($otherOwner, $otherTenant)->postJson("/api/v1/announcements/{$id}/cancel")->assertNotFound();
        $this->api($otherUser, $otherTenant)->patchJson("/api/v1/me/announcements/{$id}/read")->assertNotFound();
        $this->api($otherOwner, $this->tenant)->getJson('/api/v1/announcements')->assertNotFound();
        $this->api($this->owner)->postJson('/api/v1/announcements', $this->message(['employee_ids' => [$this->ayu->id, $otherEmployee->id]]))
            ->assertUnprocessable()->assertJsonValidationErrors('employee_ids');
        $this->api($this->owner)->postJson('/api/v1/announcements', $this->message(['tenant_id' => $otherTenant->id]))
            ->assertJsonValidationErrors('tenant_id');

        $this->api($this->ayuUser)->getJson('/api/v1/announcements')->assertForbidden();
        $this->api($this->ayuUser)->postJson('/api/v1/announcements', $this->message())->assertForbidden();
        $this->api($this->ayuUser)->postJson("/api/v1/announcements/{$id}/cancel")->assertForbidden();
        $this->api($this->owner)->getJson('/api/v1/me/announcements')->assertForbidden();
        $this->assertSame(1, Announcement::query()->count());
    }

    public function test_invalid_messages_are_rejected(): void
    {
        $cases = [
            'title' => ['title' => ' '],
            'type' => ['type' => 'party'],
            'starts_at' => ['starts_at' => null],
            'ends_at' => ['ends_at' => '2027-01-05T08:59'],
            'remind_minutes_before' => ['remind_minutes_before' => 7],
            'employee_ids' => ['employee_ids' => []],
            'audience' => ['audience' => 'department'],
        ];
        foreach ($cases as $field => $input) {
            $this->api($this->owner)->postJson('/api/v1/announcements', $this->message($input))
                ->assertUnprocessable()->assertJsonValidationErrors($field);
        }
        // Local times: 08:00 in Jakarta is an hour ago, and 09:10 is too soon for a 15 minute reminder.
        $this->api($this->owner)->postJson('/api/v1/announcements', $this->message(['starts_at' => '2027-01-04T08:00']))
            ->assertJsonValidationErrors('starts_at');
        $this->api($this->owner)->postJson('/api/v1/announcements', $this->message(['starts_at' => '2027-01-04T09:10', 'remind_minutes_before' => 15]))
            ->assertJsonValidationErrors('remind_minutes_before');
        $this->api($this->owner)->postJson('/api/v1/announcements', $this->message(['type' => 'announcement', 'starts_at' => null, 'remind_minutes_before' => 15]))
            ->assertJsonValidationErrors('remind_minutes_before');
        $this->api($this->owner)->postJson('/api/v1/announcements', $this->message(['audience' => 'all', 'employee_ids' => [$this->ayu->id]]))
            ->assertJsonValidationErrors('employee_ids');
        CompanyProfile::query()->where('tenant_id', $this->tenant->id)->update(['timezone' => 'Nowhere']);
        $this->api($this->owner)->postJson('/api/v1/announcements', $this->message())->assertConflict();
        $this->assertSame(0, Announcement::query()->count());

        CompanyProfile::query()->where('tenant_id', $this->tenant->id)->update(['timezone' => 'Asia/Jakarta']);
        $this->api($this->owner)->postJson('/api/v1/announcements', $this->message(['type' => 'announcement', 'starts_at' => null]))->assertCreated();
    }

    public function test_the_reminder_is_sent_once_and_never_after_cancellation_or_the_start(): void
    {
        $id = $this->send(['remind_minutes_before' => 60]);
        $cancelled = $this->send(['remind_minutes_before' => 60]);
        $this->api($this->owner)->postJson("/api/v1/announcements/{$cancelled}/cancel")->assertOk();
        $late = $this->send(['starts_at' => '2027-01-04T10:30', 'remind_minutes_before' => 15]);
        $reminders = fn (string $id): int => OperationalNotification::query()
            ->where('subject_id', $id)->where('event_type', 'announcement_reminder')->count();

        Carbon::setTestNow('2027-01-05 00:59:00');
        $this->artisan('announcements:remind')->assertSuccessful();
        $this->assertSame(0, $reminders($id));

        Carbon::setTestNow('2027-01-05 01:00:00');
        $this->artisan('announcements:remind')->assertSuccessful();
        $this->artisan('announcements:remind')->assertSuccessful();
        $this->assertSame(1, $reminders($id));
        $this->assertSame(0, $reminders($cancelled));
        $this->assertSame(0, $reminders($late));
        $this->assertNotNull(Announcement::query()->findOrFail($id)->reminded_at);
    }

    public function test_cancelling_notifies_recipients_once_and_not_after_the_start(): void
    {
        $id = $this->send();
        $started = $this->send(['starts_at' => '2027-01-04T10:00']);
        $this->api($this->hr)->postJson("/api/v1/announcements/{$id}/cancel")->assertOk();
        $this->api($this->hr)->postJson("/api/v1/announcements/{$id}/cancel")->assertConflict();
        $this->assertSame(1, OperationalNotification::query()->where('event_type', 'announcement_cancelled')->count());
        $this->assertDatabaseHas('announcements', ['id' => $id, 'cancelled_by_user_id' => $this->hr->id]);
        $this->assertNotNull($this->api($this->ayuUser)->patchJson("/api/v1/me/announcements/{$id}/read")->json('data.cancelled_at'));

        Carbon::setTestNow('2027-01-04 03:01:00');
        $this->api($this->hr)->postJson("/api/v1/announcements/{$started}/cancel")->assertConflict();
    }

    public function test_hr_sends_and_follows_a_message_in_the_portal(): void
    {
        $this->actingAs($this->hr, 'web')->get(route('portal.announcements'))->assertOk()
            ->assertInertia(fn (Assert $page) => $page->component('Portal/Announcements', false)
                ->where('timezone', 'Asia/Jakarta')
                ->has('employees', 3)
                ->where('employees.0.has_account', true)
                ->where('employees.2.has_account', false));

        $this->actingAs($this->hr, 'web')
            ->post(route('portal.announcements.store', $this->tenant->id), $this->message(['employee_ids' => [$this->ayu->id, $this->withoutAccount->id]]))
            ->assertSessionHasNoErrors()->assertRedirect(route('portal.announcements', ['tenant' => $this->tenant->id]));
        $announcement = Announcement::query()->sole();
        $this->api($this->ayuUser)->patchJson("/api/v1/me/announcements/{$announcement->id}/read")->assertOk();

        $show = route('portal.announcements.show', [$this->tenant->id, $announcement->id]);
        $this->actingAs($this->hr, 'web')->get(route('portal.announcements', ['type' => 'meeting', 'search' => 'rapat']))
            ->assertInertia(fn (Assert $page) => $page->has('announcements.data', 1)
                ->where('announcements.data.0.read_count', 1)->where('announcements.data.0.recipient_count', 2)
                ->where('announcements.data.0.show_url', $show));
        $this->actingAs($this->hr, 'web')->get($show)->assertOk()
            ->assertInertia(fn (Assert $page) => $page->component('Portal/Announcement', false)
                ->where('announcement.body', 'Bahas target.')
                ->has('recipients.data', 2)
                ->where('recipients.data.0.has_account', true)
                ->whereNot('recipients.data.0.read_at', null)
                ->where('recipients.data.1.has_account', false));

        $cancel = route('portal.announcements.cancel', [$this->tenant->id, $announcement->id]);
        [$otherTenant, $otherOwner] = $this->company();
        $this->actingAs($otherOwner, 'web')->get($show)->assertNotFound();
        $this->actingAs($otherOwner, 'web')->post(route('portal.announcements.cancel', [$otherTenant->id, $announcement->id]))->assertNotFound();
        $this->actingAs($this->ayuUser, 'web')->get(route('portal.announcements'))->assertForbidden();
        $this->actingAs($this->ayuUser, 'web')->post($cancel)->assertNotFound();

        $this->actingAs($this->owner, 'web')->post($cancel)->assertSessionHasNoErrors();
        $this->actingAs($this->owner, 'web')->post($cancel)->assertSessionHasErrors(['form' => 'Pesan ini sudah dibatalkan.']);
    }

    /** @param array<string, mixed> $input */
    private function send(array $input = []): string
    {
        return $this->api($this->owner)->postJson('/api/v1/announcements', $this->message($input))->assertCreated()->json('data.id');
    }

    /**
     * @param  array<string, mixed>  $input
     * @return array<string, mixed>
     */
    private function message(array $input = []): array
    {
        $message = [
            'type' => 'meeting', 'title' => 'Rapat bulanan', 'body' => 'Bahas target.', 'location' => 'Ruang Mawar',
            'starts_at' => '2027-01-05T09:00', 'audience' => 'selected', 'employee_ids' => [$this->ayu->id], ...$input,
        ];
        if ($message['audience'] === 'all' && ! isset($input['employee_ids'])) {
            unset($message['employee_ids']);
        }

        return $message;
    }

    /** @return array{Tenant, User} */
    private function company(): array
    {
        $tenant = Tenant::factory()->create();
        CompanyProfile::factory()->create(['tenant_id' => $tenant->id, 'timezone' => 'Asia/Jakarta']);

        return [$tenant, $this->member($tenant, 'owner')];
    }

    private function member(Tenant $tenant, string $role): User
    {
        $user = User::factory()->create();
        $user->tenants()->attach($tenant->id, ['role' => $role]);

        return $user;
    }

    /** @return array{Employee, User} */
    private function employee(Tenant $tenant, string $name): array
    {
        $employee = Employee::factory()->forTenant($tenant)->create(['first_name' => $name, 'status' => 'active']);
        $user = User::factory()->create();
        EmployeeUserLink::factory()->create([
            'tenant_id' => $tenant->id, 'employee_id' => $employee->id, 'user_id' => $user->id, 'effective_from' => '2026-01-01',
        ]);

        return [$employee, $user];
    }

    private function api(User $user, ?Tenant $tenant = null): static
    {
        return $this->actingAs($user, 'sanctum')->withHeader('X-Tenant-ID', ($tenant ?? $this->tenant)->id);
    }
}
