<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('attendance_records', function (Blueprint $table): void {
            $table->dateTime('corrected_at', 6)->nullable()->after('unpaid_break_minutes');
        });
    }

    public function down(): void
    {
        if (DB::table('attendance_records')->whereNotNull('corrected_at')->exists()) {
            throw new LogicException('Cannot roll back while corrected attendance records exist.');
        }

        Schema::table('attendance_records', function (Blueprint $table): void {
            $table->dropColumn('corrected_at');
        });
    }
};
