<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('telegram_accounts', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->unique()->constrained()->cascadeOnDelete();
            $table->unsignedBigInteger('telegram_user_id')->unique();
            $table->bigInteger('chat_id');
            $table->string('username', 64)->nullable();
            $table->string('first_name', 120)->nullable();
            $table->string('last_name', 120)->nullable();
            $table->string('language_code', 12)->nullable();
            $table->foreignId('active_business_id')->nullable()->constrained('businesses')->nullOnDelete();
            $table->timestamp('linked_at');
            $table->timestamps();
            $table->index('chat_id');
        });

        Schema::create('telegram_link_tokens', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->foreignId('business_id')->nullable()->constrained()->cascadeOnDelete();
            $table->char('token_hash', 64)->unique();
            $table->timestamp('expires_at');
            $table->timestamp('used_at')->nullable();
            $table->timestamps();
            $table->index(['user_id', 'expires_at']);
        });

        Schema::create('telegram_mini_apps', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_id')->unique()->constrained()->cascadeOnDelete();
            $table->boolean('is_enabled')->default(false);
            $table->string('mode', 16)->default('shared'); // shared | custom_bot
            $table->boolean('show_all_products')->default(false);
            $table->boolean('pickup_enabled')->default(true);
            $table->boolean('delivery_enabled')->default(false);
            $table->boolean('takeaway_enabled')->default(true);
            $table->string('button_text_en', 64)->default('Open Shop');
            $table->string('button_text_km', 64)->default('បើកហាង');
            $table->text('welcome_message_en')->nullable();
            $table->text('welcome_message_km')->nullable();
            $table->text('custom_bot_token')->nullable(); // encrypted cast
            $table->unsignedBigInteger('custom_bot_id')->nullable()->unique();
            $table->string('custom_bot_username', 64)->nullable();
            $table->string('custom_bot_name', 120)->nullable();
            $table->string('webhook_secret', 64)->nullable();
            $table->timestamp('webhook_registered_at')->nullable();
            $table->timestamp('published_at')->nullable();
            $table->timestamps();
            $table->index(['is_enabled', 'mode']);
        });

        Schema::create('telegram_bot_states', function (Blueprint $table) {
            $table->unsignedBigInteger('telegram_user_id')->primary();
            $table->string('state', 48);
            $table->json('payload')->nullable();
            $table->timestamp('expires_at');
            $table->timestamps();
            $table->index('expires_at');
        });

        // Backfill telegram_mini_app entitlement as enabled for all existing plans
        // (admins can adjust per-plan availability anytime from Admin → Plans).
        $planIds = DB::table('plans')->pluck('id');
        foreach ($planIds as $planId) {
            $exists = DB::table('plan_entitlements')
                ->where('plan_id', $planId)
                ->where('key', 'telegram_mini_app')
                ->exists();
            if (! $exists) {
                DB::table('plan_entitlements')->insert([
                    'plan_id' => $planId,
                    'key' => 'telegram_mini_app',
                    'value' => '1',
                ]);
            }
        }
    }

    public function down(): void
    {
        DB::table('plan_entitlements')->where('key', 'telegram_mini_app')->delete();
        Schema::dropIfExists('telegram_bot_states');
        Schema::dropIfExists('telegram_mini_apps');
        Schema::dropIfExists('telegram_link_tokens');
        Schema::dropIfExists('telegram_accounts');
    }
};
