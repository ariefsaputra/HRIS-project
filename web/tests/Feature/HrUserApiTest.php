<?php

namespace Tests\Feature;

use App\Models\HrInvitation;
use App\Models\Tenant;
use App\Models\User;
use App\Notifications\HrInvitationNotification;
use App\Services\Authentication\HrUserService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Notifications\AnonymousNotifiable;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Notification;
use Illuminate\Testing\TestResponse;
use Inertia\Testing\AssertableInertia;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class HrUserApiTest extends TestCase
{
    use RefreshDatabase;

    private const PASSWORD = 'HrPassword!12345';

    private Tenant $tenant;

    private User $owner;

    protected function setUp(): void
    {
        parent::setUp();
        Notification::fake();
        $this->tenant = Tenant::factory()->create(['name' => 'PT Contoh']);
        $this->owner = $this->member('owner');
    }

    public function test_invited_person_creates_an_hr_account_that_the_owner_can_revoke(): void
    {
        $id = $this->invite('hr@example.test')->assertCreated()
            ->assertJsonPath('data.status', 'pending')->assertJsonMissingPath('data.token_hash')->json('data.id');
        $url = $this->deliver($id);

        $this->get($url)->assertOk()->assertSee('PT Contoh')->assertSee('Nama lengkap');
        $this->post($url, ['name' => 'Hana', 'password' => self::PASSWORD, 'password_confirmation' => self::PASSWORD])
            ->assertRedirect($url)->assertSessionHasNoErrors();
        $this->get($url)->assertOk()->assertSee('Akses HR sudah aktif');
        $this->get($url)->assertGone();

        $hr = User::query()->where('email', 'hr@example.test')->sole();
        $this->assertTrue($hr->hasVerifiedEmail());
        $this->asUser($hr)->getJson('/api/v1/employees')->assertOk();
        $this->asUser($hr)->getJson('/api/v1/hr-users')->assertForbidden();

        $this->asUser($this->owner)->getJson('/api/v1/hr-users')->assertOk()
            ->assertJsonCount(1, 'data')->assertJsonPath('data.0.email', 'hr@example.test');
        $this->invite('hr@example.test')->assertConflict()->assertJsonPath('code', 'EMAIL_ALREADY_MEMBER');
        $this->postJson("/api/v1/hr-users/{$hr->id}/revoke")->assertNoContent();
        $this->postJson("/api/v1/hr-users/{$hr->id}/revoke")->assertNotFound();
        $this->asUser($hr)->getJson('/api/v1/employees')->assertNotFound();
    }

    public function test_existing_account_must_confirm_its_own_password(): void
    {
        $user = User::factory()->create(['email' => 'known@example.test', 'name' => 'Known', 'password' => self::PASSWORD]);
        $url = $this->deliver($this->invite('known@example.test')->json('data.id'));

        $this->get($url)->assertSee('Email ini sudah punya akun Orvanta')->assertDontSee('Nama lengkap');
        $this->post($url, ['password' => 'WrongPassword!1'])->assertSessionHasErrors('password');
        $this->assertDatabaseMissing('tenant_memberships', ['user_id' => $user->id]);
        $this->post($url, ['name' => 'Changed', 'password' => self::PASSWORD])->assertSessionHasNoErrors();
        $this->assertSame('Known', $user->refresh()->name);
        $this->assertTrue(Hash::check(self::PASSWORD, $user->password));
        $this->assertDatabaseHas('tenant_memberships', [
            'tenant_id' => $this->tenant->id, 'user_id' => $user->id, 'role' => 'hr', 'status' => 'active',
        ]);
    }

    public function test_resend_replaces_the_link_and_cancel_or_expiry_closes_it(): void
    {
        $id = $this->invite('hr@example.test')->json('data.id');
        $first = $this->deliver($id);
        $this->invite('hr@example.test')->assertConflict()->assertJsonPath('code', 'INVITATION_PENDING');
        $this->asUser($this->owner)->postJson("/api/v1/hr-users/invitations/{$id}/resend")->assertTooManyRequests();
        $this->travel(61)->seconds();
        $this->asUser($this->owner)->postJson("/api/v1/hr-users/invitations/{$id}/resend")->assertOk();
        $this->browse($first)->assertGone();
        $second = $this->deliver($id);
        $this->browse($second)->assertOk();
        $this->asUser($this->owner)->postJson("/api/v1/hr-users/invitations/{$id}/cancel")->assertOk()->assertJsonPath('data.status', 'cancelled');
        $this->browse($second)->assertGone();
        $this->asUser($this->owner)->postJson("/api/v1/hr-users/invitations/{$id}/resend")->assertConflict();

        $third = $this->deliver($this->invite('hr@example.test')->assertCreated()->json('data.id'));
        $this->travel(73)->hours();
        $this->browse($third)->assertGone();
        $this->post($third, ['name' => 'Hana', 'password' => self::PASSWORD, 'password_confirmation' => self::PASSWORD]);
        $this->assertDatabaseMissing('users', ['email' => 'hr@example.test']);
        $this->invite('hr@example.test')->assertCreated();
    }

    public function test_only_the_owner_of_the_company_manages_hr_users(): void
    {
        $id = $this->invite('hr@example.test')->json('data.id');
        foreach (['hr', 'employee'] as $role) {
            $this->asUser($this->member($role))->postJson('/api/v1/hr-users/invitations', ['email' => 'x@example.test'])->assertForbidden();
        }

        $other = Tenant::factory()->create();
        $otherOwner = User::factory()->create();
        $otherOwner->tenants()->attach($other, ['role' => 'owner']);
        $this->asUser($otherOwner, $other)->postJson("/api/v1/hr-users/invitations/{$id}/cancel")->assertNotFound();
        $this->getJson('/api/v1/hr-users/invitations')->assertOk()->assertJsonCount(0, 'data');
        $this->postJson("/api/v1/hr-users/{$this->owner->id}/revoke")->assertNotFound();
        $this->asUser($this->owner)->postJson("/api/v1/hr-users/{$this->owner->id}/revoke")->assertNotFound();
    }

    public function test_owner_manages_hr_users_from_the_portal_settings(): void
    {
        $this->withoutVite();
        $settings = "/portal/pengaturan?tenant={$this->tenant->id}";
        $path = "/portal/pengaturan/{$this->tenant->id}/pengguna-hr";
        $hr = $this->member('hr');

        $this->actingAs($this->owner)->post($path, ['email' => 'baru@example.test'])->assertRedirect($settings)->assertSessionHasNoErrors();
        $this->post($path, ['email' => 'baru@example.test'])->assertSessionHasErrors('email');
        $this->get($settings)->assertInertia(fn (AssertableInertia $page) => $page
            ->has('hrAccess.users', 1)->where('hrAccess.users.0.email', $hr->email)
            ->has('hrAccess.invitations', 1)->where('hrAccess.invitations.0.email', 'baru@example.test'));

        $this->delete("{$path}/undangan/".HrInvitation::query()->sole()->id)->assertRedirect($settings);
        $this->actingAs($hr)->get($settings)->assertInertia(fn (AssertableInertia $page) => $page->where('hrAccess', null));
        $this->post($path, ['email' => 'lain@example.test'])->assertForbidden();
        $this->actingAs($this->owner)->delete("{$path}/{$hr->id}")->assertRedirect($settings);
        $this->actingAs($hr)->get($settings)->assertForbidden();
    }

    private function invite(string $email): TestResponse
    {
        return $this->asUser($this->owner)->postJson('/api/v1/hr-users/invitations', ['email' => $email]);
    }

    private function deliver(string $id): string
    {
        $this->assertGreaterThan(0, DB::table('jobs')->count());
        app(HrUserService::class)->deliver($id);
        $this->assertNotNull(HrInvitation::query()->findOrFail($id)->sent_at);
        $url = '';
        Notification::assertSentOnDemand(HrInvitationNotification::class, function ($notification) use (&$url): bool {
            $url = $notification->toMail(new AnonymousNotifiable)->actionUrl;

            return true;
        });

        $this->browse($url)->assertOk();

        return $url;
    }

    /** Opens a link in a browser that has no session or API token. */
    private function browse(string $url): TestResponse
    {
        $this->app['auth']->forgetGuards();
        $this->app['auth']->shouldUse('web');

        return $this->get($url);
    }

    private function member(string $role): User
    {
        $user = User::factory()->create();
        $user->tenants()->attach($this->tenant, ['role' => $role]);

        return $user;
    }

    private function asUser(User $user, ?Tenant $tenant = null): static
    {
        Sanctum::actingAs($user);

        return $this->withHeader('X-Tenant-ID', ($tenant ?? $this->tenant)->id);
    }
}
