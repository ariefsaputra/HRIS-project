<?php

namespace Tests\Feature;

use App\Jobs\SendPushNotification;
use App\Models\CompanyProfile;
use App\Models\Employee;
use App\Models\EmployeeUserLink;
use App\Models\OperationalNotification;
use App\Models\OvertimeApprovalStep;
use App\Models\OvertimeRequest;
use App\Models\PushDevice;
use App\Models\Tenant;
use App\Models\User;
use App\Services\OperationalNotificationService;
use App\Services\Push\PushDeviceService;
use App\Services\Push\PushMessage;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\Client\Request;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Notification;
use Illuminate\Support\Str;
use RuntimeException;
use Tests\TestCase;

class PushNotificationTest extends TestCase
{
    use RefreshDatabase;

    private string $keyFile;

    private string $publicKey;

    protected function setUp(): void
    {
        parent::setUp();
        $key = openssl_pkey_new(['private_key_bits' => 2048, 'private_key_type' => OPENSSL_KEYTYPE_RSA]);
        openssl_pkey_export($key, $privateKey);
        $this->publicKey = openssl_pkey_get_details($key)['key'];
        $this->keyFile = tempnam(sys_get_temp_dir(), 'fcm');
        file_put_contents($this->keyFile, json_encode([
            'project_id' => 'orvanta-test', 'client_email' => 'push@orvanta-test.example', 'private_key' => $privateKey,
        ]));
        config(['services.firebase.credentials' => $this->keyFile]);
        Http::preventStrayRequests();
        Notification::fake();
    }

    protected function tearDown(): void
    {
        @unlink($this->keyFile);
        parent::tearDown();
    }

    public function test_a_phone_is_registered_for_the_current_session_and_removed_with_it(): void
    {
        [, $user] = $this->fixture();
        [, $other] = $this->fixture();
        $this->putJson('/api/v1/me/push-device', ['fid' => 'phone'])->assertUnauthorized();
        $first = $this->register($user, 'phone-a');
        $this->withToken($first)->putJson('/api/v1/me/push-device', ['fid' => 'phone-a'])->assertNoContent();
        $this->assertSame(1, PushDevice::query()->count());
        $this->withToken($first)->putJson('/api/v1/me/push-device', [])->assertUnprocessable()->assertJsonValidationErrors('fid');

        // Firebase replaces the id of the same phone.
        $this->withToken($first)->putJson('/api/v1/me/push-device', ['fid' => 'phone-a2'])->assertNoContent();
        $this->assertSame(['phone-a2'], PushDevice::query()->pluck('fid')->all());

        // Someone else signs in on the same phone, so the first user must stop receiving there.
        $second = $this->register($other, 'phone-a2');
        $this->assertSame($other->id, PushDevice::query()->sole()->user_id);

        $this->app['auth']->forgetGuards();
        $this->withToken($second)->postJson('/api/v1/auth/logout')->assertNoContent();
        $this->assertSame(0, PushDevice::query()->count());
    }

    public function test_the_worker_sends_the_message_to_the_recipients_phones_only(): void
    {
        [$tenant, $user, $employee] = $this->fixture();
        [, $other] = $this->fixture();
        $this->device($user, 'phone-1');
        $this->device($user, 'phone-2');
        $this->device($other, 'phone-other');
        $this->fakeFirebase();

        $notification = $this->notify($tenant, $employee, 'payslip_published', ['period' => '2026-12']);
        $this->assertSame(2, $this->pushJobs());
        for ($run = 0; $run < 3; $run++) {
            Artisan::call('queue:work', ['connection' => 'email-outbox', '--once' => true, '--timeout' => 45]);
        }

        $sent = $this->sentMessages();
        $this->assertEqualsCanonicalizing(['phone-1', 'phone-2'], array_column($sent, 'fid'));
        $this->assertSame(['title' => 'Slip gaji', 'body' => 'Slip gaji Desember 2026 sudah terbit.'], $sent[0]['notification']);
        $this->assertSame([
            'notification_id' => $notification->id, 'tenant_id' => $tenant->id,
            'event_type' => 'payslip_published', 'subject_id' => $notification->subject_id,
        ], $sent[0]['data']);
        $this->assertSame('sent', $notification->refresh()->email_status);

        // One signed login to Google covers the whole worker run.
        $logins = Http::recorded(fn (Request $request): bool => $request->url() === 'https://oauth2.googleapis.com/token');
        $this->assertCount(1, $logins);
        [$header, $claims, $signature] = explode('.', $logins->first()[0]['assertion']);
        $decode = fn (string $part): string => base64_decode(strtr($part, '-_', '+/'));
        $this->assertSame(1, openssl_verify("{$header}.{$claims}", $decode($signature), $this->publicKey, OPENSSL_ALGO_SHA256));
        $this->assertSame('push@orvanta-test.example', json_decode($decode($claims), true)['iss']);
    }

    public function test_bulk_notifications_queue_push_and_other_events_do_not(): void
    {
        [$tenant, $user, $employee] = $this->fixture();
        $this->device($user, 'phone-1');
        DB::transaction(fn () => app(OperationalNotificationService::class)->forEmployees(
            $tenant, [$employee->id], 'announcement_published', (string) Str::uuid(), ['type' => 'meeting', 'title' => 'Rapat', 'starts_at' => null],
        ));
        $this->assertSame(1, $this->pushJobs());
        $this->notify($tenant, $employee, 'attendance_correction_decided', ['status' => 'approved']);
        $this->assertSame(1, $this->pushJobs());

        unlink($this->keyFile);
        $this->notify($tenant, $employee, 'payslip_published', ['period' => '2026-12']);
        $this->assertSame(1, $this->pushJobs(), 'Push stays off without a service account key.');
        $this->assertSame(3, OperationalNotification::query()->count());
    }

    public function test_push_is_not_sent_after_access_ends_or_once_read(): void
    {
        [$tenant, $user, $employee] = $this->fixture();
        [, $other] = $this->fixture();
        $device = $this->device($user, 'phone-1');
        $foreign = $this->device($other, 'phone-other');
        $this->fakeFirebase();
        $service = app(OperationalNotificationService::class);
        $notification = OperationalNotification::factory()->forEmployee($employee, $user)->create(['details' => ['period' => '2026-12']]);

        $service->deliverPush($notification->id, $foreign->id);
        $notification->update(['read_at' => now()]);
        $service->deliverPush($notification->id, $device->id);
        $notification->update(['read_at' => null]);
        DB::table('tenant_memberships')->where('tenant_id', $tenant->id)->where('user_id', $user->id)->update(['status' => 'revoked']);
        $service->deliverPush($notification->id, $device->id);
        Http::assertNothingSent();

        DB::table('tenant_memberships')->where('tenant_id', $tenant->id)->where('user_id', $user->id)->update(['status' => 'active']);
        $service->deliverPush($notification->id, $device->id);
        $this->assertCount(1, $this->sentMessages());
    }

    public function test_the_current_approver_gets_push_until_the_step_moves_on(): void
    {
        [$tenant, , $employee] = $this->fixture();
        $owner = $tenant->users()->wherePivot('role', 'owner')->sole();
        $device = $this->device($owner, 'phone-owner');
        $this->fakeFirebase();
        $request = OvertimeRequest::factory()->create([
            'tenant_id' => $tenant->id, 'employee_id' => $employee->id, 'created_by_user_id' => $owner->id, 'status' => 'pending',
        ]);
        $step = OvertimeApprovalStep::query()->create([
            'tenant_id' => $tenant->id, 'overtime_request_id' => $request->id, 'step_order' => 1,
            'approver_user_id' => $owner->id, 'status' => 'pending',
        ]);
        $service = app(OperationalNotificationService::class);
        DB::transaction(fn () => $service->forOwner(
            $tenant, $employee->id, $owner->id, 'overtime_approval_needed', $request->id, ['step_order' => 1],
        ));
        $this->assertSame(1, $this->pushJobs());
        $notification = OperationalNotification::query()->sole();
        $service->deliverPush($notification->id, $device->id);
        $this->assertSame(
            ['title' => 'Lembur', 'body' => 'Pengajuan lembur menunggu keputusan Anda.'],
            $this->sentMessages()[0]['notification'],
        );

        $step->update(['status' => 'approved']);
        $service->deliverPush($notification->id, $device->id);
        $this->assertCount(1, $this->sentMessages());
    }

    public function test_dead_phones_are_removed_and_temporary_failures_are_retried(): void
    {
        [, $user, $employee] = $this->fixture();
        $device = $this->device($user, 'phone-1');
        $notification = OperationalNotification::factory()->forEmployee($employee, $user)->create(['details' => ['period' => '2026-12']]);
        $service = app(OperationalNotificationService::class);
        $this->fakeFirebase(
            Http::response(['error' => ['status' => 'UNAVAILABLE']], 503),
            Http::response(['error' => ['status' => 'NOT_FOUND', 'details' => [['errorCode' => 'UNREGISTERED']]]], 404),
        );
        try {
            $service->deliverPush($notification->id, $device->id);
            $this->fail('A temporary failure must be retried by the queue.');
        } catch (RuntimeException $exception) {
            $this->assertSame('Firebase rejected the message (503 UNAVAILABLE).', $exception->getMessage());
        }
        $this->assertModelExists($device);
        $service->deliverPush($notification->id, $device->id);
        $this->assertModelMissing($device);
    }

    public function test_message_text_and_expiry(): void
    {
        [, $user, $employee] = $this->fixture();
        Carbon::setTestNow('2027-01-05 01:00:00');
        $text = function (string $event, array $details) use ($user, $employee): ?array {
            $notification = OperationalNotification::factory()->forEmployee($employee, $user)
                ->create(['event_type' => $event, 'details' => $details]);
            $message = PushMessage::for($notification, 'phone');

            return $message === null ? null : [...array_values($message['notification']), $message['android']['ttl']];
        };
        $event = ['type' => 'visit', 'title' => 'Kunjungan klien', 'starts_at' => '2027-01-05T02:00:00+00:00'];
        $this->assertSame(['Kunjungan', 'Kunjungan klien', '86400s'], $text('announcement_published', $event));
        $this->assertSame(['Pengingat', 'Kunjungan klien, 05/01/2027 09.00', '3600s'], $text('announcement_reminder', $event));
        $this->assertSame(['Dibatalkan', 'Kunjungan klien', '86400s'], $text('announcement_cancelled', $event));
        $this->assertSame(['Cuti', 'Pengajuan cuti Anda ditolak.', '86400s'], $text('leave_decided', ['status' => 'rejected']));
        $this->assertSame(['Lembur', 'Pengajuan lembur Anda disetujui.', '86400s'], $text('overtime_decided', ['status' => 'approved']));
        Carbon::setTestNow('2027-01-05 02:00:00');
        $this->assertNull($text('announcement_reminder', $event));
    }

    /** @return array{Tenant, User, Employee} */
    private function fixture(): array
    {
        $tenant = Tenant::factory()->create();
        CompanyProfile::factory()->forTenant($tenant)->create(['timezone' => 'Asia/Jakarta']);
        $owner = User::factory()->create(['email_verified_at' => now()]);
        $owner->tenants()->attach($tenant->id, ['role' => 'owner']);
        $user = User::factory()->create(['email_verified_at' => now()]);
        $employee = Employee::factory()->forTenant($tenant)->create();
        EmployeeUserLink::factory()->create([
            'tenant_id' => $tenant->id, 'employee_id' => $employee->id, 'user_id' => $user->id,
            'effective_from' => '2025-01-01', 'created_by_user_id' => $owner->id,
        ]);

        return [$tenant, $user, $employee];
    }

    private function register(User $user, string $fid): string
    {
        $session = $user->createToken('phone')->plainTextToken;
        $this->app['auth']->forgetGuards();
        $this->withToken($session)->putJson('/api/v1/me/push-device', ['fid' => $fid])->assertNoContent();

        return $session;
    }

    private function device(User $user, string $fid): PushDevice
    {
        app(PushDeviceService::class)->register($user, $user->createToken('phone')->accessToken, $fid);

        return PushDevice::query()->where('fid', $fid)->sole();
    }

    /** @param array<string, mixed> $details */
    private function notify(Tenant $tenant, Employee $employee, string $event, array $details): OperationalNotification
    {
        $subject = (string) Str::uuid();
        DB::transaction(fn () => app(OperationalNotificationService::class)->forEmployee($tenant, $employee->id, $event, $subject, $details));

        return OperationalNotification::query()->where('subject_id', $subject)->sole();
    }

    private function pushJobs(): int
    {
        return DB::table('jobs')->where('queue', 'email-outbox')
            ->where('payload', 'like', '%'.class_basename(SendPushNotification::class).'%')->count();
    }

    private function fakeFirebase(mixed ...$responses): void
    {
        $messages = Http::sequence()->whenEmpty(Http::response(['name' => 'projects/orvanta-test/messages/1']));
        foreach ($responses as $response) {
            $messages->pushResponse($response);
        }
        Http::fake([
            'https://oauth2.googleapis.com/token' => Http::response(['access_token' => 'google-token', 'expires_in' => 3599]),
            'https://fcm.googleapis.com/v1/projects/orvanta-test/messages:send' => $messages,
        ]);
    }

    /** @return list<array<string, mixed>> */
    private function sentMessages(): array
    {
        return Http::recorded(fn (Request $request): bool => $request->hasHeader('Authorization', 'Bearer google-token'))
            ->map(fn (array $pair): array => $pair[0]['message'])->values()->all();
    }
}
