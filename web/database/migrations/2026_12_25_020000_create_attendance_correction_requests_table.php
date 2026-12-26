<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('attendance_correction_requests', function (Blueprint $table): void {
            $table->engine = 'InnoDB';
            $table->uuid('id')->primary();
            $table->foreignUuid('tenant_id')->constrained('tenants')->restrictOnDelete();
            $table->uuid('employee_id');
            $table->foreignUuid('attendance_record_id')->constrained('attendance_records')->restrictOnDelete();
            $table->unsignedBigInteger('requested_by_user_id');
            $table->dateTime('proposed_clocked_out_at', 6);
            $table->text('reason');
            $table->string('status', 20)->default('pending');
            $table->unsignedBigInteger('decided_by_user_id')->nullable();
            $table->text('decision_reason')->nullable();
            $table->timestamp('decided_at')->nullable();
            $table->timestamps();
            $table->uuid('pending_record_id')->nullable()
                ->storedAs("CASE WHEN status = 'pending' THEN RTRIM(attendance_record_id) ELSE NULL END");
            $table->unique('pending_record_id', 'att_correction_pending_unique');
            $table->index(['tenant_id', 'status', 'created_at'], 'att_correction_status_index');
            $table->index(['tenant_id', 'employee_id', 'created_at'], 'att_correction_employee_index');
            $table->foreign(['tenant_id', 'employee_id'], 'att_correction_employee_fk')
                ->references(['tenant_id', 'id'])->on('employees')->restrictOnDelete();
            $table->foreign(['tenant_id', 'requested_by_user_id'], 'att_correction_requester_fk')
                ->references(['tenant_id', 'user_id'])->on('tenant_memberships')->restrictOnDelete();
            $table->foreign(['tenant_id', 'decided_by_user_id'], 'att_correction_decider_fk')
                ->references(['tenant_id', 'user_id'])->on('tenant_memberships')->restrictOnDelete();
        });
    }

    public function down(): void
    {
        if (DB::table('attendance_correction_requests')->exists()) {
            throw new LogicException('Cannot roll back attendance correction requests while history exists.');
        }

        Schema::dropIfExists('attendance_correction_requests');
    }
};
