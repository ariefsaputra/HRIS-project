<?php

namespace Tests\Feature;

use App\Models\AttendanceShift;
use App\Models\AttendanceWorkSchedule;
use App\Models\Tenant;
use App\Models\User;
use App\Models\WorkLocation;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Inertia\Testing\AssertableInertia as Assert;
use Tests\TestCase;

class PortalWorkScheduleTest extends TestCase
{
    use RefreshDatabase;

    private const INPUT = [
        'name' => 'Kantor', 'working_days' => [1, 2, 3, 4, 5], 'start_time' => '08:00', 'end_time' => '17:00',
        'late_grace_minutes' => 10, 'early_departure_grace_minutes' => 0,
        'break_start_time' => '12:00', 'break_end_time' => '13:00',
    ];

    public function test_owner_sets_up_a_default_entirely_from_the_portal(): void
    {
        [$tenant, $owner] = $this->member('owner');
        $location = WorkLocation::factory()->forTenant($tenant)->create([
            'latitude' => -6.2, 'longitude' => 106.8, 'geofence_radius_meters' => 100,
        ]);
        $unplaced = WorkLocation::factory()->forTenant($tenant)->create(['name' => 'zz', 'latitude' => null, 'longitude' => null, 'geofence_radius_meters' => null]);
        $path = "/portal/pengaturan?tenant={$tenant->id}";
        $this->actingAs($owner)->get($path)->assertInertia(fn (Assert $page) => $page
            ->has('defaultLocations', 0)->has('defaultSchedules', 0)->has('incompleteLocations', 2)
            ->where('incompleteLocations.1.id', $unplaced->id)->where('incompleteLocations.1.timezone_url', null));

        $this->put("/portal/pengaturan/{$tenant->id}/lokasi-kerja/{$location->id}/zona-waktu", ['timezone' => 'Asia/Jakarta'])->assertRedirect($path);
        $this->post("/portal/pengaturan/{$tenant->id}/jadwal-kerja", self::INPUT)->assertRedirect($path);

        $shift = AttendanceShift::query()->with('breaks')->sole();
        $this->assertFalse((bool) $shift->ends_next_day);
        $this->assertSame([240, 300], [(int) $shift->breaks[0]->start_offset_minutes, (int) $shift->breaks[0]->end_offset_minutes]);
        $this->assertDatabaseCount('attendance_work_schedule_days', 7);
        $this->assertDatabaseHas('attendance_work_schedule_days', ['day_of_week' => 6, 'is_working_day' => false, 'shift_id' => null]);

        $this->post("/portal/pengaturan/{$tenant->id}/absensi-default", [
            'work_location_id' => $location->id, 'work_schedule_id' => AttendanceWorkSchedule::query()->sole()->id,
        ])->assertSessionHasNoErrors()->assertRedirect($path);
        $this->get($path)->assertInertia(fn (Assert $page) => $page
            ->where('defaultOverview.active.schedule', 'Kantor')->where('defaultOverview.active.location', $location->name));
    }

    public function test_overnight_and_invalid_hours(): void
    {
        [$tenant, $owner] = $this->member('owner');
        $url = "/portal/pengaturan/{$tenant->id}/jadwal-kerja";
        $this->actingAs($owner);
        $this->post($url, [...self::INPUT, 'end_time' => '08:00'])->assertSessionHasErrors('end_time');
        $this->post($url, [...self::INPUT, 'working_days' => []])->assertSessionHasErrors('working_days');
        $this->post($url, [...self::INPUT, 'break_end_time' => ''])->assertSessionHasErrors('break_end_time');
        $this->post($url, [...self::INPUT, 'break_end_time' => '18:00'])->assertSessionHasErrors('break_end_time');
        $this->assertDatabaseCount('attendance_shifts', 0);

        $this->post($url, [...self::INPUT, 'start_time' => '22:00', 'end_time' => '06:00', 'break_start_time' => '23:30', 'break_end_time' => '00:30'])
            ->assertSessionHasNoErrors();
        $shift = AttendanceShift::query()->with('breaks')->sole();
        $this->assertTrue((bool) $shift->ends_next_day);
        $this->assertSame([90, 150], [(int) $shift->breaks[0]->start_offset_minutes, (int) $shift->breaks[0]->end_offset_minutes]);
    }

    public function test_only_the_owner_of_the_company_can_change_settings(): void
    {
        [$tenant] = $this->member('owner');
        [, $stranger] = $this->member('owner');
        $hr = User::factory()->create();
        $hr->tenants()->attach($tenant, ['role' => 'hr']);
        $location = WorkLocation::factory()->forTenant($tenant)->create();
        $url = "/portal/pengaturan/{$tenant->id}";

        $this->actingAs($hr)->post("{$url}/jadwal-kerja", self::INPUT)->assertForbidden();
        $this->put("{$url}/lokasi-kerja/{$location->id}/zona-waktu", ['timezone' => 'Asia/Jakarta'])->assertForbidden();
        $this->actingAs($stranger)->post("{$url}/jadwal-kerja", self::INPUT)->assertNotFound();
        $own = $stranger->tenants()->first();
        $this->put("/portal/pengaturan/{$own->id}/lokasi-kerja/{$location->id}/zona-waktu", ['timezone' => 'Asia/Jakarta'])->assertNotFound();
        $this->assertDatabaseCount('attendance_work_schedules', 0);
        $this->assertDatabaseCount('attendance_location_settings', 0);
    }

    /** @return array{0: Tenant, 1: User} */
    private function member(string $role): array
    {
        $tenant = Tenant::factory()->create();
        $user = User::factory()->create();
        $user->tenants()->attach($tenant, ['role' => $role]);

        return [$tenant, $user];
    }
}
