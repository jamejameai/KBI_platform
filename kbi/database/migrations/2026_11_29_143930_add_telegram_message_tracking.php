<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('telegram_accounts', function (Blueprint $table) {
            $table->unsignedBigInteger('last_menu_message_id')->nullable()->after('active_business_id');
        });

        Schema::create('telegram_display_sessions', function (Blueprint $table) {
            $table->bigInteger('chat_id')->primary();
            $table->unsignedBigInteger('message_id');
            $table->string('slug', 80)->nullable();
            $table->string('locale', 8)->default('km');
            $table->timestamps();
            $table->index('updated_at');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('telegram_display_sessions');
        Schema::table('telegram_accounts', function (Blueprint $table) {
            $table->dropColumn('last_menu_message_id');
        });
    }
};
