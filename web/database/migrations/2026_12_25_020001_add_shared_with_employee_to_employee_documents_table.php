<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Existing documents stay hidden from employees until an owner shares them.
     */
    public function up(): void
    {
        Schema::table('employee_documents', function (Blueprint $table): void {
            $table->boolean('shared_with_employee')->default(false);
        });
    }

    public function down(): void
    {
        Schema::table('employee_documents', function (Blueprint $table): void {
            $table->dropColumn('shared_with_employee');
        });
    }
};
