<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('hr_invitations', function (Blueprint $table): void {
            $table->engine = 'InnoDB';
            $table->uuid('id')->primary();
            $table->foreignUuid('tenant_id')->constrained('tenants')->restrictOnDelete();
            $table->string('email');
            $table->string('status', 20)->default('pending');
            $table->char('token_hash', 64)->nullable();
            $table->timestamp('expires_at');
            $table->timestamp('last_requested_at');
            $table->timestamp('sent_at')->nullable();
            $table->unsignedBigInteger('invited_by_user_id');
            $table->unsignedBigInteger('accepted_user_id')->nullable();
            $table->timestamp('accepted_at')->nullable();
            $table->timestamp('cancelled_at')->nullable();
            $table->timestamps();
            $table->string('pending_email')->nullable()
                ->storedAs("CASE WHEN status = 'pending' THEN email ELSE NULL END");
            $table->unique(['tenant_id', 'pending_email'], 'hr_invitations_pending_email_unique');
            $table->index(['tenant_id', 'created_at'], 'hr_invitations_tenant_index');
            $table->foreign(['tenant_id', 'invited_by_user_id'], 'hr_invitations_inviter_fk')
                ->references(['tenant_id', 'user_id'])->on('tenant_memberships')->restrictOnDelete();
            $table->foreign(['tenant_id', 'accepted_user_id'], 'hr_invitations_accepted_fk')
                ->references(['tenant_id', 'user_id'])->on('tenant_memberships')->restrictOnDelete();
        });
    }

    public function down(): void
    {
        if (DB::table('hr_invitations')->exists()) {
            throw new LogicException('Cannot roll back HR invitations while invitation history exists.');
        }

        Schema::dropIfExists('hr_invitations');
    }
};
