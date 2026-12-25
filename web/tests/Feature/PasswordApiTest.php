<?php

namespace Tests\Feature;

use App\Jobs\SendPasswordResetEmail;
use App\Models\Tenant;
use App\Models\User;
use App\Notifications\PasswordChangedNotification;
use App\Notifications\ResetPasswordNotification;
use App\Services\Authentication\PasswordService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Notification;
use Illuminate\Support\Facades\Password;
use Tests\TestCase;

class PasswordApiTest extends TestCase
{
    use RefreshDatabase;

    private const NEW_PASSWORD = 'BrandNewPassword!456';

    public function test_forgotten_password_is_reset_once_from_the_emailed_link(): void
    {
        Notification::fake();
        $user = User::factory()->create(['email' => 'ayu@example.test']);
        $user->createToken('Old phone');

        $this->postJson('/api/v1/auth/password/forgot', ['email' => ' Ayu@example.test '])->assertAccepted();
        $this->runQueuedEmail();

        $url = null;
        Notification::assertSentTo($user, ResetPasswordNotification::class, function ($notification) use ($user, &$url): bool {
            $url = $notification->toMail($user)->actionUrl;

            return true;
        });
        $token = basename((string) parse_url($url, PHP_URL_PATH));
        $this->assertStringNotContainsString($token, (string) DB::table('password_reset_tokens')->value('token'));
        $this->get($url)->assertOk()->assertSee('Buat kata sandi baru')->assertHeader('Referrer-Policy', 'same-origin');

        $input = [
            'email' => 'ayu@example.test', 'token' => $token,
            'password' => self::NEW_PASSWORD, 'password_confirmation' => self::NEW_PASSWORD,
        ];
        $this->postJson('/api/v1/auth/password/reset', [...$input, 'token' => 'wrong'])
            ->assertUnprocessable()->assertJsonPath('code', 'RESET_TOKEN_INVALID');
        $this->postJson('/api/v1/auth/password/reset', $input)->assertNoContent();
        $this->assertTrue(Hash::check(self::NEW_PASSWORD, $user->refresh()->password));
        $this->assertSame(0, $user->tokens()->count());
        $this->runQueuedEmail();
        Notification::assertSentTo($user, PasswordChangedNotification::class);

        $this->postJson('/api/v1/auth/password/reset', $input)
            ->assertUnprocessable()->assertJsonPath('code', 'RESET_TOKEN_INVALID');
    }

    public function test_expired_link_is_rejected(): void
    {
        $user = User::factory()->create();
        $token = Password::createToken($user);
        $this->travel(61)->minutes();

        $this->postJson('/api/v1/auth/password/reset', [
            'email' => $user->email, 'token' => $token,
            'password' => self::NEW_PASSWORD, 'password_confirmation' => self::NEW_PASSWORD,
        ])->assertUnprocessable();
        $this->assertFalse(Hash::check(self::NEW_PASSWORD, $user->refresh()->password));
    }

    public function test_unknown_disabled_and_unverified_accounts_get_the_same_answer_and_no_email(): void
    {
        Notification::fake();
        User::factory()->create(['email' => 'off@example.test', 'account_status' => User::ACCOUNT_STATUS_DISABLED]);
        User::factory()->unverified()->create(['email' => 'new@example.test']);

        $answers = [];
        foreach (['off@example.test', 'new@example.test', 'none@example.test'] as $email) {
            $answers[] = $this->postJson('/api/v1/auth/password/forgot', ['email' => $email])->assertAccepted()->json();
            $this->assertSame(1, DB::table('jobs')->count());
            $this->runQueuedEmail();
        }

        $this->assertCount(1, array_unique($answers, SORT_REGULAR));
        Notification::assertNothingSent();
        (new SendPasswordResetEmail(null))->handle(app(PasswordService::class));
    }

    public function test_changing_the_password_keeps_only_the_current_device(): void
    {
        $user = User::factory()->create(['password' => 'OldPassword!1234']);
        $user->createToken('Other phone');
        $current = $user->createToken('This phone');
        $change = fn (string $old, string $new) => $this->withToken($current->plainTextToken)
            ->putJson('/api/v1/auth/password', ['current_password' => $old, 'password' => $new, 'password_confirmation' => $new]);

        $change('NotThePassword!1', self::NEW_PASSWORD)->assertUnprocessable()->assertJsonPath('code', 'CURRENT_PASSWORD_INVALID');
        $change('OldPassword!1234', 'OldPassword!1234')->assertUnprocessable()->assertJsonValidationErrors('password');
        $change('OldPassword!1234', 'short')->assertUnprocessable()->assertJsonValidationErrors('password');
        $change('OldPassword!1234', self::NEW_PASSWORD)->assertNoContent();

        $this->assertTrue(Hash::check(self::NEW_PASSWORD, $user->refresh()->password));
        $this->assertSame([$current->accessToken->id], $user->tokens()->pluck('id')->all());
    }

    public function test_password_change_requires_a_session(): void
    {
        $this->putJson('/api/v1/auth/password', [])->assertUnauthorized();
    }

    public function test_reset_works_from_the_web_pages(): void
    {
        $user = User::factory()->create();
        $this->get('/lupa-kata-sandi')->assertOk()->assertSee('Kirim tautan');
        $this->post('/lupa-kata-sandi', ['email' => $user->email])->assertRedirect('/lupa-kata-sandi');
        $this->get('/lupa-kata-sandi')->assertSee('Periksa email Anda');

        $input = [
            'email' => $user->email, 'token' => Password::createToken($user),
            'password' => self::NEW_PASSWORD, 'password_confirmation' => self::NEW_PASSWORD,
        ];
        $this->actingAs($user)->post('/atur-ulang-kata-sandi', $input)->assertRedirect('/atur-ulang-kata-sandi/selesai');
        $this->assertGuest();
        $this->get('/atur-ulang-kata-sandi/selesai')->assertOk()->assertSee('Kata sandi baru tersimpan');
        $this->post('/atur-ulang-kata-sandi', $input)->assertSessionHasErrors('token');
    }

    public function test_portal_session_ends_when_the_password_is_reset_elsewhere(): void
    {
        $this->withoutVite();
        $user = User::factory()->create(['password' => 'OldPassword!1234']);
        $user->tenants()->attach(Tenant::factory()->create(), ['role' => 'owner']);
        $this->post('/portal', ['email' => $user->email, 'password' => 'OldPassword!1234']);
        $this->get('/portal/dashboard')->assertOk();

        app(PasswordService::class)->reset([
            'email' => $user->email, 'token' => Password::createToken($user), 'password' => self::NEW_PASSWORD,
        ]);
        $this->app['auth']->forgetGuards();

        $this->get('/portal/dashboard')->assertRedirect('/portal');
        $this->assertGuest();
    }

    private function runQueuedEmail(): void
    {
        Artisan::call('queue:work', ['connection' => 'email-outbox', '--once' => true, '--timeout' => 45]);
        $this->assertSame(0, DB::table('jobs')->count());
        $this->assertSame(0, DB::table('failed_jobs')->count());
    }
}
