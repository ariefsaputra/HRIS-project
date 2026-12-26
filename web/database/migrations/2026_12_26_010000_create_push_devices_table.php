<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('push_devices', function (Blueprint $table): void {
            $table->engine = 'InnoDB';
            $table->uuid('id')->primary();
            $table->foreignId('user_id')->constrained('users')->cascadeOnDelete();
            // Logout, suspension, and password changes delete the session, which stops push to that phone.
            $table->foreignId('personal_access_token_id')->unique()->constrained('personal_access_tokens')->cascadeOnDelete();
            // Firebase installation id. The hash keeps the unique check case-sensitive on MySQL.
            $table->string('fid');
            $table->string('fid_hash', 64)->unique();
            $table->timestamps();
        });
    }

    /** The app registers its phone again when it opens, so no history is lost. */
    public function down(): void
    {
        Schema::dropIfExists('push_devices');
    }
};
