<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Identity, business workspace, subscriptions and platform administration.
 * Money is always stored as integer minor units (USD cents, whole KHR riel).
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('business_types', function (Blueprint $table) {
            $table->id();
            $table->string('key', 40)->unique();
            $table->string('name_en');
            $table->string('name_km');
            $table->json('capabilities'); // e.g. ["tables","menu","kitchen","variants","appointments"]
            $table->unsignedSmallInteger('sort')->default(0);
            $table->timestamps();
        });

        Schema::create('businesses', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_type_id')->constrained()->restrictOnDelete();
            $table->foreignId('owner_user_id')->constrained('users')->restrictOnDelete();
            $table->string('name');
            $table->string('name_km')->nullable();
            $table->string('slug', 80)->unique();
            $table->text('description')->nullable();
            $table->text('description_km')->nullable();
            $table->string('phone', 32)->nullable();
            $table->string('email')->nullable();
            $table->string('address')->nullable();
            $table->string('logo_path')->nullable();
            $table->string('banner_path')->nullable();
            $table->char('base_currency', 3)->default('USD');
            $table->string('timezone', 64)->default('Asia/Phnom_Penh');
            $table->string('default_locale', 5)->default('km');
            $table->string('status', 16)->default('active'); // active | suspended
            $table->string('suspended_reason')->nullable();
            $table->boolean('is_demo')->default(false);
            // Operations
            $table->boolean('allow_negative_stock')->default(false);
            $table->string('stock_deduction', 16)->default('on_complete'); // on_accept | on_complete
            $table->unsignedInteger('tax_rate_bp')->default(0); // basis points, 1000 = 10%
            $table->boolean('tax_inclusive')->default(true);
            $table->json('business_hours')->nullable();
            // Storefront / ordering
            $table->boolean('menu_published')->default(false);
            $table->boolean('qr_ordering_enabled')->default(true);
            $table->boolean('online_ordering_enabled')->default(false);
            $table->boolean('takeaway_enabled')->default(true);
            $table->boolean('pickup_enabled')->default(true);
            $table->boolean('delivery_enabled')->default(false);
            $table->boolean('order_tracking_enabled')->default(true);
            // Payments (non-secret config only; secrets are encrypted)
            $table->json('payment_methods')->nullable(); // enabled method keys
            $table->string('khqr_account_id')->nullable();
            $table->string('khqr_merchant_name')->nullable();
            $table->string('payway_merchant_id')->nullable();
            $table->text('payway_api_key')->nullable(); // encrypted cast
            // Notifications
            $table->boolean('notify_telegram_orders')->default(false);
            $table->text('telegram_bot_token')->nullable(); // encrypted cast
            $table->string('telegram_chat_id', 64)->nullable();
            // Support access granted by the owner (time-boxed, audited)
            $table->timestamp('support_access_until')->nullable();
            $table->unsignedInteger('next_order_number')->default(1);
            $table->timestamps();
            $table->softDeletes();
            $table->index(['status', 'created_at']);
        });

        Schema::table('users', function (Blueprint $table) {
            $table->foreign('current_business_id')->references('id')->on('businesses')->nullOnDelete();
        });

        Schema::create('branches', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_id')->constrained()->cascadeOnDelete();
            $table->string('name');
            $table->string('address')->nullable();
            $table->string('phone', 32)->nullable();
            $table->boolean('is_main')->default(false);
            $table->boolean('is_active')->default(true);
            $table->timestamps();
            $table->softDeletes();
            $table->index(['business_id', 'is_active']);
        });

        Schema::create('memberships', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_id')->constrained()->cascadeOnDelete();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->string('role', 24); // owner | manager | cashier | kitchen | staff
            $table->json('permissions')->nullable(); // {"grant":[],"revoke":[]}
            $table->string('status', 16)->default('active'); // active | revoked
            $table->foreignId('invited_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamp('joined_at')->nullable();
            $table->timestamp('revoked_at')->nullable();
            $table->timestamps();
            $table->unique(['business_id', 'user_id']);
        });

        // Empty assignment set = access to all branches.
        Schema::create('membership_branch', function (Blueprint $table) {
            $table->foreignId('membership_id')->constrained()->cascadeOnDelete();
            $table->foreignId('branch_id')->constrained()->cascadeOnDelete();
            $table->primary(['membership_id', 'branch_id']);
        });

        Schema::create('invitations', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_id')->constrained()->cascadeOnDelete();
            $table->string('email');
            $table->string('role', 24);
            $table->json('branch_ids')->nullable();
            $table->char('token_hash', 64)->unique();
            $table->foreignId('invited_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamp('expires_at');
            $table->timestamp('accepted_at')->nullable();
            $table->timestamp('revoked_at')->nullable();
            $table->timestamps();
            $table->index(['business_id', 'email']);
        });

        Schema::create('audit_logs', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_id')->nullable()->constrained()->nullOnDelete();
            $table->foreignId('user_id')->nullable()->constrained()->nullOnDelete();
            $table->string('scope', 16); // business | platform | security
            $table->string('action', 80);
            $table->string('subject_type', 80)->nullable();
            $table->unsignedBigInteger('subject_id')->nullable();
            $table->json('properties')->nullable();
            $table->string('ip_address', 45)->nullable();
            $table->string('user_agent', 255)->nullable();
            $table->timestamp('created_at')->useCurrent();
            $table->index(['business_id', 'created_at']);
            $table->index(['scope', 'created_at']);
        });

        // ---------- Subscriptions ----------
        Schema::create('plans', function (Blueprint $table) {
            $table->id();
            $table->string('slug', 40)->unique();
            $table->string('name_en');
            $table->string('name_km');
            $table->string('description_en')->nullable();
            $table->string('description_km')->nullable();
            $table->bigInteger('price_minor')->default(0);
            $table->char('currency', 3)->default('USD');
            $table->unsignedSmallInteger('billing_period_months')->default(1);
            $table->unsignedSmallInteger('trial_days')->default(0);
            $table->boolean('is_active')->default(true);
            $table->boolean('is_public')->default(true);
            $table->boolean('is_default')->default(false); // fallback plan when a subscription lapses
            $table->unsignedSmallInteger('sort')->default(0);
            $table->timestamps();
        });

        Schema::create('plan_entitlements', function (Blueprint $table) {
            $table->id();
            $table->foreignId('plan_id')->constrained()->cascadeOnDelete();
            $table->string('key', 48);
            $table->string('value', 32)->nullable(); // null = unlimited; "1"/"0" for features
            $table->unique(['plan_id', 'key']);
        });

        Schema::create('subscriptions', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_id')->constrained()->cascadeOnDelete();
            $table->foreignId('plan_id')->constrained()->restrictOnDelete();
            $table->string('status', 16); // trialing | active | past_due | expired | cancelled
            $table->timestamp('trial_ends_at')->nullable();
            $table->timestamp('current_period_start')->nullable();
            $table->timestamp('current_period_end')->nullable();
            $table->timestamp('cancelled_at')->nullable();
            $table->timestamps();
            $table->index(['business_id', 'status']);
        });

        Schema::create('subscription_invoices', function (Blueprint $table) {
            $table->id();
            $table->foreignId('subscription_id')->constrained()->cascadeOnDelete();
            $table->foreignId('business_id')->constrained()->cascadeOnDelete();
            $table->foreignId('plan_id')->constrained()->restrictOnDelete();
            $table->bigInteger('amount_minor');
            $table->char('currency', 3);
            $table->date('period_start');
            $table->date('period_end');
            $table->string('status', 16)->default('pending'); // pending | paid | void
            $table->timestamp('paid_at')->nullable();
            $table->string('payment_reference')->nullable();
            $table->foreignId('recorded_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamps();
            $table->index(['status', 'paid_at']);
        });

        // ---------- Platform ----------
        Schema::create('platform_settings', function (Blueprint $table) {
            $table->id();
            $table->string('key', 64)->unique();
            $table->json('value')->nullable();
            $table->timestamps();
        });

        Schema::create('inquiries', function (Blueprint $table) {
            $table->id();
            $table->string('name');
            $table->string('email')->nullable();
            $table->string('phone', 32)->nullable();
            $table->string('business_name')->nullable();
            $table->text('message');
            $table->string('status', 16)->default('new'); // new | in_progress | closed
            $table->text('admin_note')->nullable();
            $table->foreignId('handled_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamps();
            $table->index(['status', 'created_at']);
        });

        Schema::create('support_requests', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_id')->constrained()->cascadeOnDelete();
            $table->foreignId('user_id')->nullable()->constrained()->nullOnDelete();
            $table->string('subject');
            $table->text('body');
            $table->string('status', 16)->default('open'); // open | answered | closed
            $table->text('admin_reply')->nullable();
            $table->foreignId('replied_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamp('replied_at')->nullable();
            $table->timestamps();
            $table->index(['status', 'created_at']);
        });

        Schema::create('announcements', function (Blueprint $table) {
            $table->id();
            $table->string('title_en');
            $table->string('title_km')->nullable();
            $table->text('body_en')->nullable();
            $table->text('body_km')->nullable();
            $table->string('audience', 16)->default('public'); // public | businesses
            $table->boolean('is_published')->default(false);
            $table->timestamp('published_at')->nullable();
            $table->timestamps();
        });

        Schema::create('cms_blocks', function (Blueprint $table) {
            $table->id();
            $table->string('page', 40);
            $table->string('key', 60);
            $table->string('title_en')->nullable();
            $table->string('title_km')->nullable();
            $table->text('body_en')->nullable();
            $table->text('body_km')->nullable();
            $table->unsignedSmallInteger('sort')->default(0);
            $table->boolean('is_published')->default(true);
            $table->timestamps();
            $table->unique(['page', 'key']);
        });

        Schema::create('apk_releases', function (Blueprint $table) {
            $table->id();
            $table->string('version', 32);
            $table->unsignedInteger('build_number');
            $table->text('notes_en')->nullable();
            $table->text('notes_km')->nullable();
            $table->string('file_path');
            $table->unsignedBigInteger('file_size');
            $table->char('checksum_sha256', 64);
            $table->timestamp('released_at')->nullable();
            $table->boolean('is_active')->default(false);
            $table->unsignedInteger('download_count')->default(0);
            $table->foreignId('uploaded_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamps();
            $table->unique('build_number');
        });
    }

    public function down(): void
    {
        foreach (['apk_releases', 'cms_blocks', 'announcements', 'support_requests', 'inquiries', 'platform_settings',
            'subscription_invoices', 'subscriptions', 'plan_entitlements', 'plans', 'audit_logs', 'invitations',
            'membership_branch', 'memberships', 'branches'] as $t) {
            Schema::dropIfExists($t);
        }
        Schema::table('users', fn (Blueprint $t) => $t->dropForeign(['current_business_id']));
        Schema::dropIfExists('businesses');
        Schema::dropIfExists('business_types');
    }
};
