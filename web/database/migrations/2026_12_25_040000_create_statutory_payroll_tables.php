<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('statutory_payroll_settings', function (Blueprint $table): void {
            $table->engine = 'InnoDB';
            $table->uuid('id')->primary();
            $table->foreignUuid('tenant_id')->constrained('tenants')->restrictOnDelete();
            $table->date('effective_date');
            $table->unsignedInteger('revision');
            $table->boolean('overtime_enabled');
            $table->boolean('bpjs_enabled');
            $table->boolean('income_tax_enabled');
            $table->decimal('jkk_rate', 5, 2);
            $table->decimal('pension_wage_cap', 18, 2);
            $table->decimal('health_wage_cap', 18, 2);
            $table->decimal('health_wage_floor', 18, 2)->nullable();
            $table->unsignedBigInteger('created_by_user_id');
            $table->timestamps();
            $table->unique(['tenant_id', 'effective_date', 'revision'], 'statutory_payroll_revision_unique');
            $table->foreign(['tenant_id', 'created_by_user_id'], 'statutory_payroll_creator_fk')
                ->references(['tenant_id', 'user_id'])->on('tenant_memberships')->restrictOnDelete();
        });
        Schema::create('employee_payroll_profiles', function (Blueprint $table): void {
            $table->engine = 'InnoDB';
            $table->uuid('id')->primary();
            $table->foreignUuid('tenant_id')->constrained('tenants')->restrictOnDelete();
            $table->uuid('employee_id');
            $table->string('ptkp_status', 4);
            $table->boolean('bpjs_employment');
            $table->boolean('bpjs_pension');
            $table->boolean('bpjs_health');
            $table->timestamps();
            $table->unique(['tenant_id', 'employee_id'], 'employee_payroll_profile_unique');
            $table->foreign(['tenant_id', 'employee_id'], 'employee_payroll_profile_employee_fk')
                ->references(['tenant_id', 'id'])->on('employees')->restrictOnDelete();
        });
    }

    public function down(): void
    {
        if (DB::table('statutory_payroll_settings')->exists() || DB::table('employee_payroll_profiles')->exists()) {
            throw new LogicException('Cannot roll back statutory payroll while its settings exist.');
        }

        Schema::dropIfExists('employee_payroll_profiles');
        Schema::dropIfExists('statutory_payroll_settings');
    }
};
