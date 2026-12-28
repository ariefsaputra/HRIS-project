<?php

namespace App\Http\Controllers\Concerns;

use App\Models\AttendanceDefaultConfiguration;
use App\Models\AttendanceWorkSchedule;
use App\Models\Tenant;
use App\Models\WorkLocation;
use App\Services\Attendance\AttendanceDefaultConfigurationService;
use App\Services\HrCore\CompanySetupService;
use App\Tenancy\TenantContext;
use Illuminate\Http\RedirectResponse;

/**
 * Props for the location, schedule, and attendance default forms, shared by Pengaturan and the setup wizard.
 */
trait PresentsAttendanceSetup
{
    /**
     * @return array<string, mixed>
     */
    private function attendanceSetup(Tenant $tenant): array
    {
        app(TenantContext::class)->set($tenant);
        $config = app(AttendanceDefaultConfigurationService::class)->overview();
        $format = fn (?AttendanceDefaultConfiguration $item): ?array => $item === null ? null : [
            'location' => $item->workLocation->name,
            'schedule' => $item->workSchedule->name,
            'timezone' => $item->company_timezone,
            'effective_from' => $item->effective_from->toDateString(),
        ];
        $locations = app(CompanySetupService::class)->attendanceLocations($tenant);

        return [
            'defaultOverview' => [
                'active' => $format($config['active']),
                'upcoming' => $format($config['upcoming']),
                'next_effective_from' => $config['next_effective_from'],
            ],
            'defaultLocations' => $locations->map(fn (WorkLocation $location): array => [
                'id' => $location->id,
                'name' => $location->name,
                'timezone' => $location->attendanceSettings->timezone,
            ]),
            'incompleteLocations' => WorkLocation::query()->where('tenant_id', $tenant->id)->where('is_active', true)
                ->whereNotIn('id', $locations->pluck('id'))->orderBy('name')->get()
                ->map(fn (WorkLocation $location): array => [
                    'id' => $location->id,
                    'name' => $location->name,
                    'timezone_url' => $location->hasUsableGeofence()
                        ? route('portal.settings.work-location.timezone', [$tenant->id, $location->id]) : null,
                ])->values(),
            'defaultSchedules' => AttendanceWorkSchedule::query()->where('tenant_id', $tenant->id)->where('is_active', true)
                ->orderBy('name')->get(['id', 'name', 'code']),
            'workScheduleUrl' => route('portal.settings.work-schedule.store', $tenant->id),
            'defaultUrl' => route('portal.settings.attendance-default', $tenant->id),
            'workLocationUrl' => route('portal.settings.work-location.store', $tenant->id),
            'reverseGeocodeUrl' => route('portal.settings.work-location.reverse', $tenant->id),
            'mapStyleUrl' => $this->mapStyleUrl(),
            'geocodingAvailable' => filled(config('services.overpass.geocoding_key')),
        ];
    }

    /** The forms are used on two pages; return to the wizard when it sent the request. */
    private function attendanceSetupRedirect(string $tenantId): RedirectResponse
    {
        $fromWizard = url()->previousPath() === route('portal.setup', absolute: false);

        return redirect()->route($fromWizard ? 'portal.setup' : 'portal.settings', ['tenant' => $tenantId]);
    }

    /** Overpass when its maps-only key is set, otherwise the keyless OpenFreeMap style. */
    private function mapStyleUrl(): string
    {
        $key = trim((string) config('services.overpass.maps_public_key'));

        return $key === ''
            ? config('services.openfreemap.style_url')
            : 'https://api.overpass.ch/v1/'.rawurlencode($key).'/maps/styles/light.json?lang=en';
    }
}
