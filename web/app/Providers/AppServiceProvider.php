<?php

namespace App\Providers;

use App\Models\User;
use App\Services\Push\FirebaseMessaging;
use App\Tenancy\TenantContext;
use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Database\Events\MigrationsStarted;
use Illuminate\Database\MySqlConnection;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Event;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;
use Illuminate\Support\Str;

class AppServiceProvider extends ServiceProvider
{
    /**
     * Register any application services.
     */
    public function register(): void
    {
        $this->app->scoped(TenantContext::class);
        // Shared so one worker run reuses a single Google access token.
        $this->app->singleton(FirebaseMessaging::class);
    }

    /**
     * Bootstrap any application services.
     */
    public function boot(): void
    {
        // Tanpa ini, MariaDB sebelum 10.10 menambahkan ON UPDATE pada kolom timestamp wajib.
        Event::listen(MigrationsStarted::class, function (): void {
            $connection = DB::connection();

            if ($connection instanceof MySqlConnection && $connection->isMaria()) {
                $connection->statement('SET SESSION explicit_defaults_for_timestamp = 1');
            }
        });

        Gate::define('view-report-summary', function (User $user): bool {
            $tenantId = app(TenantContext::class)->current()->getKey();

            return $user->isActive() && $user->hasVerifiedEmail()
                && $user->activeTenants()->whereKey($tenantId)
                    ->wherePivotIn('role', ['owner', 'hr'])->exists();
        });

        Gate::define('create-employee', function (User $user): bool {
            $tenantId = app(TenantContext::class)->current()->getKey();

            return $user->isActive() && $user->hasVerifiedEmail()
                && $user->activeTenants()->whereKey($tenantId)
                    ->wherePivotIn('role', ['owner', 'hr'])->exists();
        });

        Gate::define('view-employees', function (User $user): bool {
            $tenantId = app(TenantContext::class)->current()->getKey();

            return $user->isActive() && $user->hasVerifiedEmail()
                && $user->activeTenants()->whereKey($tenantId)
                    ->wherePivotIn('role', ['owner', 'hr'])->exists();
        });

        Gate::define('manage-announcements', function (User $user): bool {
            $tenantId = app(TenantContext::class)->current()->getKey();

            return $user->isActive() && $user->hasVerifiedEmail()
                && $user->activeTenants()->whereKey($tenantId)
                    ->wherePivotIn('role', ['owner', 'hr'])->exists();
        });

        Gate::define('manage-attendance-configuration', function (User $user): bool {
            $tenantId = app(TenantContext::class)->current()->getKey();

            return $user->isActive() && $user->hasVerifiedEmail()
                && $user->activeTenants()->whereKey($tenantId)
                    ->wherePivotIn('role', ['owner', 'hr'])->exists();
        });

        RateLimiter::for('auth', function (Request $request): array {
            $email = Str::lower(trim((string) $request->input('email')));

            return [
                Limit::perMinute(5)->by('auth-email:'.$request->ip().'|'.$email),
                Limit::perMinute(30)->by('auth-ip:'.$request->ip()),
            ];
        });

        RateLimiter::for('auth-login', function (Request $request): array {
            $limits = [
                Limit::perMinute(30)->by('auth-login-ip:'.$request->ip()),
            ];
            $email = Str::lower(trim((string) $request->input('email')));

            if (filter_var($email, FILTER_VALIDATE_EMAIL) !== false) {
                $emailKey = hash_hmac('sha256', $email, (string) config('app.key'));

                $limits[] = Limit::perMinute(10)->by('auth-login-email:'.$emailKey);
                $limits[] = Limit::perMinute(5)->by('auth-login-email-ip:'.$request->ip().'|'.$emailKey);
            }

            return $limits;
        });

        RateLimiter::for('portal-login', function (Request $request): array {
            $email = Str::lower(trim((string) $request->input('email')));
            $emailKey = hash_hmac('sha256', $email, (string) config('app.key'));

            return [
                Limit::perMinute(30)->by('portal-login-ip:'.$request->ip()),
                Limit::perMinute(10)->by('portal-login-email:'.$emailKey),
                Limit::perMinute(5)->by('portal-login-email-ip:'.$request->ip().'|'.$emailKey),
            ];
        });

        RateLimiter::for('auth-resend-verification', function (Request $request): array {
            $email = Str::lower(trim((string) $request->input('email')));
            $emailKey = hash_hmac('sha256', $email, (string) config('app.key'));

            return [
                Limit::perMinute(3)->by('auth-resend-email:'.$emailKey),
                Limit::perMinute(10)->by('auth-resend-ip:'.$request->ip()),
            ];
        });

        RateLimiter::for('password-forgot', function (Request $request): array {
            $email = Str::lower(trim((string) $request->input('email')));
            $emailKey = hash_hmac('sha256', $email, (string) config('app.key'));

            return [
                Limit::perMinute(10)->by('password-forgot-ip:'.$request->ip()),
                Limit::perMinute(3)->by('password-forgot-email:'.$emailKey),
                Limit::perHour(10)->by('password-forgot-email-hour:'.$emailKey),
            ];
        });

        RateLimiter::for('password-reset', function (Request $request): Limit {
            return Limit::perMinute(10)->by('password-reset-ip:'.$request->ip());
        });

        RateLimiter::for('password-change', function (Request $request): Limit {
            return Limit::perMinute(5)->by('password-change-user:'.($request->user()?->getAuthIdentifier() ?? $request->ip()));
        });

        RateLimiter::for('email-verification-link', function (Request $request): Limit {
            return Limit::perMinute(10)->by('email-verification-ip:'.$request->ip());
        });

        RateLimiter::for('hr-core', function (Request $request): Limit {
            return Limit::perMinute(120)->by('hr-core:'.$request->ip());
        });

        // A page of the employee list loads up to 20 photos, so they do not share the hr-core limit.
        RateLimiter::for('employee-photos', function (Request $request): Limit {
            return Limit::perMinute(300)->by('employee-photos:'.($request->user()?->getAuthIdentifier() ?? $request->ip()));
        });

        RateLimiter::for('hr-core-files', function (Request $request): Limit {
            return Limit::perMinute(10)->by('hr-core-files:'.$request->ip());
        });

        RateLimiter::for('employee-invitation-register', function (Request $request): array {
            $invitation = (string) $request->route('invitation');
            $capabilityKey = hash_hmac('sha256', $invitation, (string) config('app.key'));

            return [
                Limit::perMinute(5)->by('employee-invitation-register:'.$request->ip().'|'.$capabilityKey),
                Limit::perMinute(30)->by('employee-invitation-register-ip:'.$request->ip()),
            ];
        });

        RateLimiter::for('employee-invitation-accept', function (Request $request): array {
            $userId = (string) ($request->user()?->getAuthIdentifier() ?? 'anonymous');

            return [
                Limit::perMinute(10)->by('employee-invitation-accept-user:'.$userId),
                Limit::perMinute(30)->by('employee-invitation-accept-ip:'.$request->ip()),
            ];
        });

        RateLimiter::for('employee-invitations', function (Request $request): array {
            $userId = (string) ($request->user()?->getAuthIdentifier() ?? 'anonymous');
            $tenantId = (string) $request->header('X-Tenant-ID', 'missing');

            return [
                Limit::perMinute(30)->by('employee-invitations-owner:'.$userId.'|'.$tenantId),
                Limit::perMinute(60)->by('employee-invitations-ip:'.$request->ip()),
            ];
        });

        RateLimiter::for('employee-self-service', function (Request $request): Limit {
            $userId = (string) ($request->user()?->getAuthIdentifier() ?? 'anonymous');

            return Limit::perMinute(60)->by('employee-self-service:'.$userId.'|'.$request->ip());
        });

        RateLimiter::for('attendance-clock', function (Request $request): array {
            $userId = (string) ($request->user()?->getAuthIdentifier() ?? 'anonymous');
            $tenantId = (string) $request->header('X-Tenant-ID', 'missing');

            return [
                Limit::perMinute(6)->by('attendance-clock-user:'.$userId.'|'.$tenantId),
                Limit::perMinute(120)->by('attendance-clock-ip:'.$request->ip()),
            ];
        });

        RateLimiter::for('attendance-photos', function (Request $request): array {
            $userId = (string) ($request->user()?->getAuthIdentifier() ?? 'anonymous');
            $tenantId = (string) $request->header('X-Tenant-ID', 'missing');

            return [
                Limit::perMinute(5)->by('attendance-photo-user:'.$userId.'|'.$tenantId),
                Limit::perMinute(120)->by('attendance-photo-ip:'.$request->ip()),
            ];
        });
    }
}
