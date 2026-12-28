<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        // Employees without an HR assignment clock with the company default.
        Schema::table('attendance_records', function (Blueprint $table): void {
            $table->uuid('employee_assignment_id')->nullable()->change();
        });

        // Each punch keeps the location and geofence it was checked against,
        // because clock-out may use another location than clock-in.
        Schema::table('attendance_events', function (Blueprint $table): void {
            $table->uuid('work_location_id')->nullable();
            $table->decimal('location_latitude', 10, 7)->nullable();
            $table->decimal('location_longitude', 10, 7)->nullable();
            $table->unsignedInteger('geofence_radius_meters')->nullable();
            $table->foreign(['tenant_id', 'work_location_id'], 'attendance_events_location_fk')
                ->references(['tenant_id', 'id'])
                ->on('work_locations')
                ->restrictOnDelete();
        });
    }

    public function down(): void
    {
        if (DB::table('attendance_records')->whereNull('employee_assignment_id')->exists()
            || DB::table('attendance_events')->whereNotNull('work_location_id')->exists()) {
            throw new LogicException('Cannot roll back multi-location attendance while attendance history uses it.');
        }

        Schema::table('attendance_events', function (Blueprint $table): void {
            $table->dropForeign(DB::getDriverName() === 'sqlite'
                ? ['tenant_id', 'work_location_id']
                : 'attendance_events_location_fk');
        });
        Schema::table('attendance_events', function (Blueprint $table): void {
            $table->dropColumn(['work_location_id', 'location_latitude', 'location_longitude', 'geofence_radius_meters']);
        });
        Schema::table('attendance_records', function (Blueprint $table): void {
            $table->uuid('employee_assignment_id')->nullable(false)->change();
        });
    }
};
