<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('company_holidays', function (Blueprint $table): void {
            $table->engine = 'InnoDB';
            $table->uuid('id')->primary();
            $table->foreignUuid('tenant_id')->constrained('tenants')->cascadeOnDelete();
            $table->date('date');
            $table->string('name', 120);
            $table->timestamps();
            $table->unique(['tenant_id', 'date'], 'company_holidays_tenant_date_unique');
        });

        Schema::table('leave_types', function (Blueprint $table): void {
            $table->unsignedSmallInteger('annual_allocation_days')->nullable();
            $table->unsignedSmallInteger('min_service_months')->default(12);
            $table->unsignedSmallInteger('max_carryover_days')->default(0);
        });

        Schema::table('leave_balances', function (Blueprint $table): void {
            $table->unsignedInteger('carried_over_days')->default(0);
        });

        // Null marks an automatic yearly grant.
        Schema::table('leave_balance_events', function (Blueprint $table): void {
            $table->unsignedBigInteger('actor_user_id')->nullable()->change();
        });
    }

    public function down(): void
    {
        if (DB::table('company_holidays')->exists()
            || DB::table('leave_types')->whereNotNull('annual_allocation_days')->exists()
            || DB::table('leave_balance_events')->whereNull('actor_user_id')->exists()) {
            throw new LogicException('Cannot roll back holidays and annual leave grants while their data exists.');
        }

        Schema::table('leave_balance_events', function (Blueprint $table): void {
            $table->unsignedBigInteger('actor_user_id')->nullable(false)->change();
        });
        Schema::table('leave_balances', function (Blueprint $table): void {
            $table->dropColumn('carried_over_days');
        });
        Schema::table('leave_types', function (Blueprint $table): void {
            $table->dropColumn(['annual_allocation_days', 'min_service_months', 'max_carryover_days']);
        });
        Schema::dropIfExists('company_holidays');
    }
};
