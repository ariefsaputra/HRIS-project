<p align="center"><a href="https://laravel.com" target="_blank"><img src="https://raw.githubusercontent.com/laravel/art/master/logo-lockup/5%20SVG/2%20CMYK/1%20Full%20Color/laravel-logolockup-cmyk-red.svg" width="400" alt="Laravel Logo"></a></p>

<p align="center">
<a href="https://github.com/laravel/framework/actions"><img src="https://github.com/laravel/framework/workflows/tests/badge.svg" alt="Build Status"></a>
<a href="https://packagist.org/packages/laravel/framework"><img src="https://img.shields.io/packagist/dt/laravel/framework" alt="Total Downloads"></a>
<a href="https://packagist.org/packages/laravel/framework"><img src="https://img.shields.io/packagist/v/laravel/framework" alt="Latest Stable Version"></a>
<a href="https://packagist.org/packages/laravel/framework"><img src="https://img.shields.io/packagist/l/laravel/framework" alt="License"></a>
</p>

## Runtime requirement

Use PHP 8.5 or newer to run this project. `composer.json` currently declares
`^8.3` as its Composer compatibility constraint; PHP 8.5+ is the documented
runtime target.

## About Laravel

Laravel is a web application framework with expressive, elegant syntax. We believe development must be an enjoyable and creative experience to be truly fulfilling. Laravel takes the pain out of development by easing common tasks used in many web projects, such as:

- [Simple, fast routing engine](https://laravel.com/docs/routing).
- [Powerful dependency injection container](https://laravel.com/docs/container).
- Multiple back-ends for [session](https://laravel.com/docs/session) and [cache](https://laravel.com/docs/cache) storage.
- Expressive, intuitive [database ORM](https://laravel.com/docs/eloquent).
- Database agnostic [schema migrations](https://laravel.com/docs/migrations).
- [Robust background job processing](https://laravel.com/docs/queues).
- [Real-time event broadcasting](https://laravel.com/docs/broadcasting).

Laravel is accessible, powerful, and provides tools required for large, robust applications.

## Local simulation data

`DemoSimulationSeeder` is an explicit, optional seeder for a non-production
database. It is not called by `DatabaseSeeder`. Check the configured database
and apply migrations before running it; it only permits the `local` and
`testing` application environments. Never use a production database even if
its application environment is misconfigured.

From PowerShell in the Laravel project directory:

```powershell
$password = Read-Host 'Demo password (at least 12 characters)' -AsSecureString
$env:DEMO_SEED_PASSWORD = [System.Net.NetworkCredential]::new('', $password).Password
try {
    php artisan db:seed --class=DemoSimulationSeeder
} finally {
    Remove-Item Env:\DEMO_SEED_PASSWORD
    Remove-Variable password
}
```

The shared password is chosen at runtime and is not reset when the seeder is
run again. Demo login accounts are `owner@orvanta-demo.invalid`,
`employee1@orvanta-demo.invalid`, and `employee2@orvanta-demo.invalid`.
The reserved `.invalid` addresses must not be used for real email.

The demo tenant contains two linked employees, organization and scheduling
data, one past attendance record per employee, pending leave and overtime,
leave balances, notifications, salary history, and draft payslips. Payroll
drafts use the backend calculator. Attendance history is synthetic and has no
selfie or GPS capture; actual clock-in/out still requires real device data and
the configured demo geofence. The seeder does not enqueue or send email.
Later actions such as approving leave or publishing payslips can enqueue
notifications, so keep outbound mail disabled while simulating.

Existing data is not deleted or overwritten. If the demo tenant already exists,
the seeder leaves it unchanged; if any demo email is already in use, it aborts.
To start over, use a separate disposable database rather than deleting existing
records. The Flutter login screen may still be disabled until its integration
is implemented.

## Administrator portal

Companies register at `/daftar`. Set `TURNSTILE_SITE_KEY` and
`TURNSTILE_SECRET_KEY` to protect registration with a Cloudflare Turnstile
captcha, then rebuild the config cache if it is used. The captcha stays off
until both keys are set.

Visit `/portal` to sign in with an existing verified, active account that has
an active `owner` or `hr` tenant membership. The portal uses Laravel sessions;
signing out ends the browser session. Access is checked again when opening the
portal pages. The employee page uses the selected company's real employee data:
owners and HR can view and create employees, while only owners can edit, change
status, or archive them. Archiving requires a resigned or terminated status and
no active contract; terminal statuses cannot be reversed. If the user belongs
to multiple companies, select one before managing employees.

The employee profile shows additional attendance-location records separately
from the primary work location. Owners can add and archive them; HR can view
them. During their period, employees on fixed shifts can clock in and out there
as well as at the primary location. Current or future records also restrict
changes to the location's geofence and timezone. The rules are in
`docs/api/v1-attendance.md`.

Owners can open `/portal/kelengkapan`, a five-step wizard that shows what
percentage of the company's required data is filled in and embeds the forms for
what is missing. `CompanySetupService` counts 13 required items equally, and
rounds down so 100% means nothing is missing: address, email, phone, and
timezone; a department and a position; a usable location, a schedule, and an
attendance default; a leave type and the leave and overtime approval flows; and
an active employee. The legal name and payroll settings are optional and not
counted. The dashboard shows owners the percentage until it reaches 100%. The
wizard never blocks other pages.

On Pengaturan, owners can select an existing location and schedule for the
company's real attendance defaults. The location of an effective HR assignment
overrides the default; employees without an HR assignment use the default.
Saving creates an effective-dated configuration version and can
affect actual attendance. A location, timezone, schedule, and shifts referenced
by a default version cannot be edited in place. Owners can create a location
with coordinates, geofence radius, and timezone in Pengaturan, set a missing
timezone on an existing location, and create a weekly schedule. The form makes
one fixed shift, with an optional unpaid break, for all chosen working days;
different shifts per day still go through the API.

The location map loads tiles from OpenFreeMap, which needs no key, allows
commercial use, and has no uptime guarantee. The viewed map area and the
browser's IP address are sent to it. To use Overpass.ch for tiles instead, set
`OVERPASS_MAPS_PUBLIC_KEY` to a **maps-only** key restricted to the site's
allowed referers; this key is visible to browsers. Set
`OVERPASS_GEOCODING_KEY` separately on the server for reverse geocoding, which
sends the selected coordinates to Overpass.ch when the owner requests an address
lookup. Do not commit either key. Without the geocoding key, address lookup
reports that it is unavailable and the address can be entered manually.
Check the provider's plan and commercial-use terms before deployment.

Cuti & Perizinan and Lembur list the selected company's real requests, with
status and employee filters. Owners can approve or reject a request while they
are its current approver; HR can only view. Overtime is shown in the company
profile timezone (UTC when unset). Leave types, balances, and approval workflows
must still be configured through the API; the pages warn when a leave type or
workflow is missing, because employees cannot submit requests until then.

The other dashboard and administration sections still show illustrative sample
data, not company data or settings. Search on those pages only filters examples
in the browser. Their administration actions, report exports, and settings
changes are not yet implemented.

For local simulation, the optional demo owner account described above can be
used after the demo database has been migrated and seeded.

## Vercel container preview

The Vercel container configuration builds Laravel with FrankenPHP and compiles
the Vite assets. It is an HTTP deployment foundation, not a production-ready
deployment of the complete HRIS. In Vercel, use the repository root and the
Container framework preset. Remove any existing Build Command or Output
Directory overrides for the previous Vite deployment, then redeploy.

Set `APP_KEY`, `APP_URL`, and the required application and MySQL environment
variables in Vercel; do not upload `.env` files. Use a separate database and
secrets for preview. Review migrations and run them separately against the
intended database after approval; the container does not run migrations.

Do not use real HR data yet. Private HR files currently use local storage, and
attendance photo recovery requires a single host and local disk. These need an
approved durable, private storage and concurrency design before scaling on
Vercel. Email queues and the scheduler also need separately provisioned
workers and scheduling; Vercel Hobby cron cannot run every minute. See the
existing [deployment runbook](docs/development/phase-2-hr-core-deployment.md)
and [outbox operations](docs/development/email-outbox-operations.md) for
additional production controls.

## Learning Laravel

Laravel has the most extensive and thorough [documentation](https://laravel.com/docs) and video tutorial library of all modern web application frameworks, making it a breeze to get started with the framework.

In addition, [Laracasts](https://laracasts.com) contains thousands of video tutorials on a range of topics including Laravel, modern PHP, unit testing, and JavaScript. Boost your skills by digging into our comprehensive video library.

You can also watch bite-sized lessons with real-world projects on [Laravel Learn](https://laravel.com/learn), where you will be guided through building a Laravel application from scratch while learning PHP fundamentals.

## Agentic Development

Laravel's predictable structure and conventions make it ideal for AI coding agents like Claude Code, Cursor, and GitHub Copilot. Install [Laravel Boost](https://laravel.com/docs/ai) to supercharge your AI workflow:

```bash
composer require laravel/boost --dev

php artisan boost:install
```

Boost provides your agent 15+ tools and skills that help agents build Laravel applications while following best practices.

## Contributing

Thank you for considering contributing to the Laravel framework! The contribution guide can be found in the [Laravel documentation](https://laravel.com/docs/contributions).

## Code of Conduct

In order to ensure that the Laravel community is welcoming to all, please review and abide by the [Code of Conduct](https://laravel.com/docs/contributions#code-of-conduct).

## Security Vulnerabilities

If you discover a security vulnerability within Laravel, please send an e-mail to Taylor Otwell via [taylor@laravel.com](mailto:taylor@laravel.com). All security vulnerabilities will be promptly addressed.

## License

The Laravel framework is open-sourced software licensed under the [MIT license](https://opensource.org/licenses/MIT).
