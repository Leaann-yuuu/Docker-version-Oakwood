<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (Schema::hasTable('tbl_device_tokens')) {
            return;
        }

        Schema::create('tbl_device_tokens', function (Blueprint $table) {
            $table->id('device_token_id');
            $table->unsignedBigInteger('user_id')->index();
            $table->string('fcm_token', 512)->unique();
            $table->string('platform', 30)->default('android');
            $table->string('device_name', 120)->nullable();
            $table->timestamp('last_used_at')->nullable();
            $table->timestamps();

            $table->foreign('user_id')
                ->references('user_id')
                ->on('tbl_users')
                ->onDelete('cascade');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('tbl_device_tokens');
    }
};
