<?php

namespace Tests\Feature;

use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Inertia\Testing\AssertableInertia as Assert;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\TestCase;

class RegistrationCaptchaTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();

        Http::preventStrayRequests();
        config([
            'email_outbox.active_key_version' => 1,
            'email_outbox.keys' => [1 => 'test-email-outbox-key-v1-0123456789'],
            'captcha.turnstile.site_key' => 'site-key',
            'captcha.turnstile.secret_key' => 'secret-key',
        ]);
    }

    public function test_page_receives_only_the_public_key(): void
    {
        $this->get('/daftar')->assertOk()->assertDontSee('secret-key')
            ->assertInertia(fn (Assert $page) => $page->where('captchaSiteKey', 'site-key'));
    }

    /**
     * @param  array<string, string|null>  $keys
     */
    #[DataProvider('incompleteKeys')]
    public function test_registration_works_without_captcha_until_both_keys_are_set(array $keys): void
    {
        config($keys);

        $this->get('/daftar')->assertInertia(fn (Assert $page) => $page->where('captchaSiteKey', null));
        $this->post('/daftar', $this->input())->assertRedirect('/daftar/periksa-email');

        $this->assertDatabaseCount('tenants', 1);
        Http::assertNothingSent();
    }

    /**
     * @return array<string, array{array<string, string|null>}>
     */
    public static function incompleteKeys(): array
    {
        return [
            'keduanya kosong' => [['captcha.turnstile.site_key' => '', 'captcha.turnstile.secret_key' => null]],
            'hanya site key' => [['captcha.turnstile.secret_key' => '']],
            'hanya secret key' => [['captcha.turnstile.site_key' => '']],
        ];
    }

    public function test_valid_token_registers_the_company(): void
    {
        $this->fakeTurnstile(['success' => true]);

        $this->post('/daftar', $this->input(['captcha_token' => 'token']))->assertRedirect('/daftar/periksa-email');

        $this->assertDatabaseCount('tenants', 1);
        Http::assertSent(fn (Request $request): bool => $request['secret'] === 'secret-key' && $request['response'] === 'token');
        Http::assertSentCount(1);
    }

    public function test_missing_token_is_rejected_on_the_page_and_the_api(): void
    {
        $this->post('/daftar', $this->input())
            ->assertSessionHasErrors(['captcha_token' => 'Selesaikan verifikasi keamanan terlebih dahulu.']);
        $this->postJson('/api/v1/auth/register', $this->input())->assertUnprocessable()->assertJsonValidationErrors('captcha_token');

        $this->assertNothingRegistered();
        Http::assertNothingSent();
    }

    public function test_rejected_token_registers_nothing(): void
    {
        $this->fakeTurnstile(['success' => false, 'error-codes' => ['timeout-or-duplicate']]);
        Log::spy();

        $this->post('/daftar', $this->input(['captcha_token' => 'bekas']))
            ->assertSessionHasErrors(['captcha_token' => 'Verifikasi keamanan gagal atau kedaluwarsa. Silakan ulangi.']);
        $this->postJson('/api/v1/auth/register', $this->input(['captcha_token' => 'bekas']))
            ->assertUnprocessable()->assertJsonValidationErrors('captcha_token');

        $this->assertNothingRegistered();
        Log::shouldNotHaveReceived('error');
    }

    public function test_api_accepts_a_valid_token(): void
    {
        $this->fakeTurnstile(['success' => true]);

        $this->postJson('/api/v1/auth/register', $this->input(['captcha_token' => 'token']))->assertAccepted();

        $this->assertDatabaseCount('tenants', 1);
    }

    public function test_token_is_not_spent_when_other_input_is_invalid(): void
    {
        $this->post('/daftar', $this->input(['email' => 'salah', 'captcha_token' => 'token']))->assertSessionHasErrors('email');

        Http::assertNothingSent();
    }

    public function test_wrong_secret_registers_nothing_and_is_logged(): void
    {
        $this->fakeTurnstile(['success' => false, 'error-codes' => ['invalid-input-secret']]);
        Log::shouldReceive('error')->once()->with('Turnstile verification failed.', ['status' => 200, 'error_codes' => ['invalid-input-secret']]);

        $this->post('/daftar', $this->input(['captcha_token' => 'token']))
            ->assertSessionHasErrors(['captcha_token' => 'Verifikasi keamanan sedang bermasalah. Coba lagi beberapa saat lagi.']);

        $this->assertNothingRegistered();
    }

    public function test_unreachable_turnstile_registers_nothing(): void
    {
        Http::fake(['challenges.cloudflare.com/*' => Http::failedConnection()]);

        $this->post('/daftar', $this->input(['captcha_token' => 'token']))
            ->assertSessionHasErrors(['captcha_token' => 'Verifikasi keamanan sedang bermasalah. Coba lagi beberapa saat lagi.']);

        $this->assertNothingRegistered();
    }

    /**
     * @param  array<string, mixed>  $body
     */
    private function fakeTurnstile(array $body): void
    {
        Http::fake(['https://challenges.cloudflare.com/turnstile/v0/siteverify' => Http::response($body)]);
    }

    private function assertNothingRegistered(): void
    {
        $this->assertDatabaseCount('users', 0);
        $this->assertDatabaseCount('tenants', 0);
    }

    /**
     * @param  array<string, string>  $overrides
     * @return array<string, string>
     */
    private function input(array $overrides = []): array
    {
        return [
            'tenant_name' => 'PT Contoh Sejahtera',
            'timezone' => 'Asia/Jakarta',
            'name' => 'Ayu Pratama',
            'email' => 'ayu@example.test',
            'password' => 'KataSandiKuat123',
            'password_confirmation' => 'KataSandiKuat123',
            'device_name' => 'Tes',
            ...$overrides,
        ];
    }
}
