<?php

namespace App\Services\HrCore;

use App\Models\CompanyHoliday;
use App\Models\LeaveConfigurationEvent;
use App\Models\Tenant;
use App\Models\User;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Support\Facades\DB;

class CompanyHolidayService
{
    /**
     * @return Collection<int, CompanyHoliday>
     */
    public function forYear(Tenant $tenant, int $year): Collection
    {
        return CompanyHoliday::query()->where('tenant_id', $tenant->getKey())
            ->whereDate('date', '>=', "{$year}-01-01")->whereDate('date', '<=', "{$year}-12-31")
            ->orderBy('date')->get();
    }

    /**
     * Add holidays, renaming any date that already has one.
     *
     * @param  list<array{date: string, name: string}>  $holidays
     */
    public function save(Tenant $tenant, User $actor, array $holidays): void
    {
        DB::transaction(function () use ($tenant, $actor, $holidays): void {
            Tenant::query()->whereKey($tenant->getKey())->lockForUpdate()->firstOrFail();
            foreach ($holidays as $holiday) {
                $existing = CompanyHoliday::query()->where('tenant_id', $tenant->getKey())->whereDate('date', $holiday['date'])->first();
                $existing === null
                    ? CompanyHoliday::query()->create(['tenant_id' => $tenant->getKey(), ...$holiday])
                    : $existing->update(['name' => $holiday['name']]);
            }
            $this->record($tenant, $actor, 'holidays_saved', ['holidays' => $holidays]);
        });
    }

    public function delete(Tenant $tenant, User $actor, string $id): void
    {
        DB::transaction(function () use ($tenant, $actor, $id): void {
            $holiday = CompanyHoliday::query()->where('tenant_id', $tenant->getKey())->lockForUpdate()->findOrFail($id);
            $holiday->delete();
            $this->record($tenant, $actor, 'holiday_deleted', ['date' => $holiday->date->toDateString(), 'name' => $holiday->name]);
        });
    }

    /**
     * @param  array<string, mixed>  $payload
     */
    private function record(Tenant $tenant, User $actor, string $event, array $payload): void
    {
        LeaveConfigurationEvent::query()->create([
            'tenant_id' => $tenant->getKey(), 'actor_user_id' => $actor->getKey(),
            'event_type' => $event, 'payload' => $payload, 'created_at' => now(),
        ]);
    }
}
