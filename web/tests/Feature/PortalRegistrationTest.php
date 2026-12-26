<?php

namespace Tests\Feature;

use App\Models\Tenant;
use App\Models\User;
use App\Services\Authentication\EmailVerificationService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Inertia\Testing\AssertableInertia as Assert;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\TestCase;

class PortalRegistrationTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();

        config([
            'email_outbox.active_key_version' => 1,
            'email_outbox.keys' => [1 => 'test-email-outbox-key-v1-0123456789'],
        ]);
    }

    public function test_guest_can_open_registration_from_the_login_page(): void
    {
        $this->get('/portal')->assertInertia(fn (Assert $page) => $page->where('registerUrl', route('registration.create')));
        $this->get('/daftar')->assertOk()->assertInertia(
            fn (Assert $page) => $page->component('Portal/Register')->where('timezones.Asia/Jakarta', 'WIB (Jakarta)')
        );
    }

    public function test_registration_creates_an_owner_who_can_log_in_after_verifying(): void
    {
        $this->post('/daftar', $this->input())->assertRedirect('/daftar/periksa-email');

        $user = User::query()->where('email', 'ayu@example.test')->firstOrFail();
        $tenant = $user->tenants()->firstOrFail();
        $this->assertSame('PT Contoh Sejahtera', $tenant->name);
        $this->assertSame('Asia/Makassar', $tenant->companyProfile->timezone);
        $this->assertTrue(Hash::check('KataSandiKuat123', $user->password));
        $this->assertDatabaseHas('tenant_memberships', ['tenant_id' => $tenant->id, 'user_id' => $user->id, 'role' => 'owner']);
        $this->assertDatabaseCount('email_outbox', 1);
        $this->assertGuest();

        $this->get('/daftar/periksa-email')->assertOk()->assertInertia(
            fn (Assert $page) => $page->component('Portal/RegisterSent')->where('email', 'ayu@example.test')
        );

        $credentials = ['email' => 'ayu@example.test', 'password' => 'KataSandiKuat123'];
        $this->post('/portal', $credentials)->assertSessionHasErrors('email');
        $this->post(app(EmailVerificationService::class)->verificationUrl($user))->assertOk()->assertSee(route('login'));
        $this->post('/portal', $credentials)->assertRedirect('/portal/dashboard');
        $this->get('/portal/dashboard')->assertOk();
    }

    public function test_existing_email_gets_the_same_response_without_any_change(): void
    {
        $user = User::factory()->create(['email' => 'ayu@example.test', 'name' => 'Nama Lama']);

        $this->post('/daftar', $this->input())->assertRedirect('/daftar/periksa-email');

        $this->assertDatabaseCount('users', 1);
        $this->assertDatabaseCount('tenants', 0);
        $this->assertDatabaseCount('email_outbox', 0);
        $this->assertSame('Nama Lama', $user->fresh()->name);
        $this->assertFalse(Hash::check('KataSandiKuat123', $user->fresh()->password));
    }

    public function test_client_supplied_tenant_and_role_are_ignored(): void
    {
        $other = Tenant::factory()->create();

        $this->post('/daftar', $this->input(['tenant_id' => $other->id, 'role' => 'hr', 'email_verified_at' => now()->toDateTimeString()]));

        $user = User::query()->where('email', 'ayu@example.test')->firstOrFail();
        $this->assertNull($user->email_verified_at);
        $this->assertSame('owner', $user->tenants()->firstOrFail()->pivot->role);
        $this->assertDatabaseMissing('tenant_memberships', ['tenant_id' => $other->id]);
    }

    /**
     * @param  array<string, string>  $input
     */
    #[DataProvider('invalidInput')]
    public function test_invalid_input_creates_nothing(array $input, string $field): void
    {
        $this->post('/daftar', $this->input($input))->assertSessionHasErrors($field);

        $this->assertDatabaseCount('users', 0);
        $this->assertDatabaseCount('tenants', 0);
    }

    /**
     * @return array<string, array{array<string, string>, string}>
     */
    public static function invalidInput(): array
    {
        return [
            'nama perusahaan kosong' => [['tenant_name' => ''], 'tenant_name'],
            'zona waktu tidak dikenal' => [['timezone' => 'Mars/Olympus'], 'timezone'],
            'email salah' => [['email' => 'bukan-email'], 'email'],
            'kata sandi pendek' => [['password' => 'pendek', 'password_confirmation' => 'pendek'], 'password'],
            'konfirmasi berbeda' => [['password_confirmation' => 'KataSandiLain123'], 'password'],
        ];
    }

    public function test_verification_email_can_be_resent(): void
    {
        $this->post('/daftar', $this->input());

        $this->post('/daftar/kirim-ulang', ['email' => 'ayu@example.test'])->assertRedirect('/daftar/periksa-email');

        $this->assertDatabaseCount('email_outbox', 2);
        $this->get('/daftar/periksa-email')->assertInertia(fn (Assert $page) => $page->where('resent', true));
    }

    public function test_confirmation_page_needs_a_registration_and_signed_in_users_skip_the_form(): void
    {
        $this->get('/daftar/periksa-email')->assertRedirect('/daftar');
        $this->actingAs(User::factory()->create())->get('/daftar')->assertRedirect('/portal');
    }

    public function test_registration_is_rate_limited(): void
    {
        for ($attempt = 0; $attempt < 5; $attempt++) {
            $this->post('/daftar', $this->input())->assertRedirect();
        }

        $this->post('/daftar', $this->input())->assertTooManyRequests();
    }

    /**
     * @param  array<string, string>  $overrides
     * @return array<string, string>
     */
    private function input(array $overrides = []): array
    {
        return [
            'tenant_name' => 'PT Contoh Sejahtera',
            'timezone' => 'Asia/Makassar',
            'name' => 'Ayu Pratama',
            'email' => 'Ayu@Example.test',
            'password' => 'KataSandiKuat123',
            'password_confirmation' => 'KataSandiKuat123',
            ...$overrides,
        ];
    }
}
