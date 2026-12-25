<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('announcements', function (Blueprint $table): void {
            $table->engine = 'InnoDB';
            $table->uuid('id')->primary();
            $table->foreignUuid('tenant_id')->constrained('tenants')->restrictOnDelete();
            $table->string('type', 20);
            $table->string('title', 150);
            $table->text('body');
            $table->string('location', 255)->nullable();
            $table->string('audience', 10);
            $table->dateTime('starts_at')->nullable();
            $table->dateTime('ends_at')->nullable();
            $table->string('timezone', 64);
            $table->dateTime('remind_at')->nullable();
            $table->dateTime('reminded_at')->nullable();
            $table->unsignedBigInteger('created_by_user_id');
            $table->unsignedBigInteger('cancelled_by_user_id')->nullable();
            $table->dateTime('cancelled_at')->nullable();
            $table->timestamps();
            $table->unique(['tenant_id', 'id'], 'announcements_tenant_id_unique');
            $table->index(['tenant_id', 'created_at'], 'announcements_tenant_index');
            $table->index(['reminded_at', 'remind_at'], 'announcements_reminder_index');
            $table->foreign(['tenant_id', 'created_by_user_id'], 'announcements_creator_fk')
                ->references(['tenant_id', 'user_id'])->on('tenant_memberships')->restrictOnDelete();
            $table->foreign(['tenant_id', 'cancelled_by_user_id'], 'announcements_canceller_fk')
                ->references(['tenant_id', 'user_id'])->on('tenant_memberships')->restrictOnDelete();
        });

        Schema::create('announcement_recipients', function (Blueprint $table): void {
            $table->engine = 'InnoDB';
            $table->uuid('id')->primary();
            $table->uuid('tenant_id');
            $table->uuid('announcement_id');
            $table->uuid('employee_id');
            $table->dateTime('read_at')->nullable();
            $table->timestamps();
            $table->unique(['announcement_id', 'employee_id'], 'announcement_recipients_unique');
            $table->index(['tenant_id', 'employee_id', 'created_at'], 'announcement_recipients_employee_index');
            $table->foreign(['tenant_id', 'announcement_id'], 'announcement_recipients_announcement_fk')
                ->references(['tenant_id', 'id'])->on('announcements')->restrictOnDelete();
            $table->foreign(['tenant_id', 'employee_id'], 'announcement_recipients_employee_fk')
                ->references(['tenant_id', 'id'])->on('employees')->restrictOnDelete();
        });
    }

    public function down(): void
    {
        if (DB::table('announcements')->exists()) {
            throw new LogicException('Cannot roll back announcements while message history exists.');
        }

        Schema::dropIfExists('announcement_recipients');
        Schema::dropIfExists('announcements');
    }
};
