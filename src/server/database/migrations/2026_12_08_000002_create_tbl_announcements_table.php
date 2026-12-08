<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (Schema::hasTable('tbl_announcements')) {
            return;
        }

        Schema::create('tbl_announcements', function (Blueprint $table) {
            $table->id('announcement_id');
            $table->unsignedBigInteger('user_id')->nullable()->index();
            $table->string('title', 150);
            $table->text('message');
            $table->string('priority', 20)->default('info'); // info | warning | urgent
            $table->boolean('is_active')->default(true);
            $table->timestamp('expires_at')->nullable();
            $table->timestamps();

            $table->foreign('user_id')
                ->references('user_id')
                ->on('tbl_users')
                ->onDelete('set null');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('tbl_announcements');
    }
};
