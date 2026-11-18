<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Catalogue, inventory, customers/debts, orders, payments and finance.
 *
 * Integrity rules:
 *  - every row carries business_id (tenant key) and is indexed by it;
 *  - money is integer minor units in the business base currency unless a
 *    `currency` column says otherwise, with the exchange rate used recorded;
 *  - stock and financial history is append-only (inventory_movements,
 *    financial_transactions, payments, refunds, order_status_histories);
 *  - order lines snapshot names/prices/costs so later edits never rewrite history.
 */
return new class extends Migration
{
    public function up(): void
    {
        // ---------- Catalogue ----------
        Schema::create('product_categories', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_id')->constrained()->cascadeOnDelete();
            $table->string('name_en');
            $table->string('name_km')->nullable();
            $table->unsignedSmallInteger('sort')->default(0);
            $table->boolean('show_on_menu')->default(true);
            $table->timestamps();
            $table->softDeletes();
            $table->index(['business_id', 'sort']);
        });

        Schema::create('products', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_id')->constrained()->cascadeOnDelete();
            $table->foreignId('product_category_id')->nullable()->constrained()->nullOnDelete();
            $table->string('type', 16)->default('goods'); // goods | service
            $table->string('name_en');
            $table->string('name_km')->nullable();
            $table->text('description_en')->nullable();
            $table->text('description_km')->nullable();
            $table->string('image_path')->nullable();
            $table->boolean('is_available')->default(true);
            $table->boolean('show_on_menu')->default(false);
            $table->boolean('track_stock')->default(true);
            $table->unsignedSmallInteger('duration_minutes')->nullable(); // services
            $table->unsignedInteger('sort')->default(0);
            $table->timestamp('archived_at')->nullable();
            $table->timestamps();
            $table->index(['business_id', 'archived_at']);
            $table->index(['business_id', 'show_on_menu']);
        });

        Schema::create('product_variants', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_id')->constrained()->cascadeOnDelete();
            $table->foreignId('product_id')->constrained()->cascadeOnDelete();
            $table->string('name_en')->default('Default');
            $table->string('name_km')->nullable();
            $table->string('sku', 64)->nullable();
            $table->string('barcode', 64)->nullable();
            $table->bigInteger('price_minor');
            $table->bigInteger('cost_minor')->default(0); // weighted average unit cost
            $table->integer('low_stock_threshold')->nullable();
            $table->boolean('is_default')->default(false);
            $table->boolean('is_active')->default(true);
            $table->unsignedInteger('sort')->default(0);
            $table->timestamps();
            $table->unique(['business_id', 'sku']);
            $table->unique(['business_id', 'barcode']);
        });

        Schema::create('modifier_groups', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_id')->constrained()->cascadeOnDelete();
            $table->string('name_en');
            $table->string('name_km')->nullable();
            $table->unsignedTinyInteger('min_select')->default(0);
            $table->unsignedTinyInteger('max_select')->default(1);
            $table->unsignedSmallInteger('sort')->default(0);
            $table->timestamps();
        });

        Schema::create('modifier_options', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_id')->constrained()->cascadeOnDelete();
            $table->foreignId('modifier_group_id')->constrained()->cascadeOnDelete();
            $table->string('name_en');
            $table->string('name_km')->nullable();
            $table->bigInteger('price_delta_minor')->default(0);
            $table->boolean('is_default')->default(false);
            $table->boolean('is_available')->default(true);
            $table->unsignedSmallInteger('sort')->default(0);
            $table->timestamps();
        });

        Schema::create('modifier_group_product', function (Blueprint $table) {
            $table->foreignId('product_id')->constrained()->cascadeOnDelete();
            $table->foreignId('modifier_group_id')->constrained()->cascadeOnDelete();
            $table->unsignedSmallInteger('sort')->default(0);
            $table->primary(['product_id', 'modifier_group_id']);
        });

        // ---------- Inventory ----------
        Schema::create('stock_levels', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_id')->constrained()->cascadeOnDelete();
            $table->foreignId('branch_id')->constrained()->cascadeOnDelete();
            $table->foreignId('product_variant_id')->constrained()->cascadeOnDelete();
            $table->integer('quantity')->default(0);
            $table->timestamps();
            $table->unique(['branch_id', 'product_variant_id']);
            $table->index(['business_id', 'quantity']);
        });

        Schema::create('suppliers', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_id')->constrained()->cascadeOnDelete();
            $table->string('name');
            $table->string('contact_person')->nullable();
            $table->string('phone', 32)->nullable();
            $table->string('address')->nullable();
            $table->text('note')->nullable();
            $table->timestamps();
            $table->softDeletes();
        });

        Schema::create('purchases', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_id')->constrained()->cascadeOnDelete();
            $table->foreignId('branch_id')->constrained()->restrictOnDelete();
            $table->foreignId('supplier_id')->nullable()->constrained()->nullOnDelete();
            $table->string('reference', 64)->nullable();
            $table->string('status', 16)->default('received'); // received | cancelled
            $table->char('currency', 3);
            $table->bigInteger('total_minor');
            $table->bigInteger('base_total_minor');
            $table->decimal('exchange_rate', 14, 4);
            $table->boolean('paid')->default(true);
            $table->timestamp('received_at');
            $table->foreignId('user_id')->nullable()->constrained()->nullOnDelete();
            $table->text('note')->nullable();
            $table->timestamps();
            $table->index(['business_id', 'received_at']);
        });

        Schema::create('purchase_items', function (Blueprint $table) {
            $table->id();
            $table->foreignId('purchase_id')->constrained()->cascadeOnDelete();
            $table->foreignId('product_variant_id')->constrained()->restrictOnDelete();
            $table->integer('quantity');
            $table->bigInteger('unit_cost_minor'); // in purchase currency
            $table->bigInteger('line_total_minor');
        });

        Schema::create('stock_transfers', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_id')->constrained()->cascadeOnDelete();
            $table->foreignId('from_branch_id')->constrained('branches')->restrictOnDelete();
            $table->foreignId('to_branch_id')->constrained('branches')->restrictOnDelete();
            $table->foreignId('product_variant_id')->constrained()->restrictOnDelete();
            $table->integer('quantity');
            $table->foreignId('user_id')->nullable()->constrained()->nullOnDelete();
            $table->string('note')->nullable();
            $table->timestamps();
        });

        Schema::create('inventory_movements', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_id')->constrained()->cascadeOnDelete();
            $table->foreignId('branch_id')->constrained()->restrictOnDelete();
            $table->foreignId('product_variant_id')->constrained()->restrictOnDelete();
            $table->string('type', 24); // opening | purchase | adjustment | sale | sale_reversal | refund | transfer_in | transfer_out
            $table->integer('quantity'); // signed
            $table->integer('balance_after');
            $table->bigInteger('unit_cost_minor')->nullable();
            $table->string('reference_type', 40)->nullable();
            $table->unsignedBigInteger('reference_id')->nullable();
            $table->foreignId('user_id')->nullable()->constrained()->nullOnDelete();
            $table->string('note')->nullable();
            $table->timestamp('created_at')->useCurrent();
            $table->index(['business_id', 'product_variant_id', 'created_at'], 'inv_mov_business_variant_created_idx'); // MySQL 64-char limit
            $table->index(['reference_type', 'reference_id']);
        });

        // ---------- Customers & debts ----------
        Schema::create('customers', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_id')->constrained()->cascadeOnDelete();
            $table->string('name');
            $table->string('phone', 32)->nullable();
            $table->string('email')->nullable();
            $table->string('address')->nullable();
            $table->text('note')->nullable();
            $table->timestamps();
            $table->softDeletes();
            $table->index(['business_id', 'phone']);
            $table->index(['business_id', 'name']);
        });

        // ---------- Tables (restaurant capability) ----------
        Schema::create('dining_tables', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_id')->constrained()->cascadeOnDelete();
            $table->foreignId('branch_id')->nullable()->constrained()->nullOnDelete();
            $table->string('name', 40);
            $table->unsignedSmallInteger('seats')->nullable();
            $table->char('qr_token', 40)->unique(); // rotate to invalidate printed QR codes
            $table->boolean('is_active')->default(true);
            $table->timestamps();
            $table->softDeletes();
        });

        // ---------- Cash sessions ----------
        Schema::create('cash_sessions', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_id')->constrained()->cascadeOnDelete();
            $table->foreignId('branch_id')->constrained()->restrictOnDelete();
            $table->foreignId('opened_by')->nullable()->constrained('users')->nullOnDelete();
            $table->foreignId('closed_by')->nullable()->constrained('users')->nullOnDelete();
            $table->bigInteger('opening_float_minor');
            $table->bigInteger('expected_cash_minor')->nullable();
            $table->bigInteger('counted_cash_minor')->nullable();
            $table->bigInteger('difference_minor')->nullable();
            $table->timestamp('opened_at');
            $table->timestamp('closed_at')->nullable();
            $table->string('note')->nullable();
            $table->timestamps();
            $table->index(['business_id', 'branch_id', 'closed_at']);
        });

        // ---------- Orders (single engine for POS, QR and online) ----------
        Schema::create('orders', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_id')->constrained()->cascadeOnDelete();
            $table->foreignId('branch_id')->nullable()->constrained()->restrictOnDelete();
            $table->unsignedInteger('number');
            $table->string('channel', 16);      // pos | qr | online
            $table->string('fulfillment', 16);  // dine_in | takeaway | pickup | delivery
            $table->string('status', 16);       // new | accepted | rejected | preparing | ready | served | completed | cancelled
            $table->string('payment_status', 24)->default('unpaid'); // unpaid | partially_paid | paid | credit | refunded | partially_refunded
            $table->foreignId('dining_table_id')->nullable()->constrained()->nullOnDelete();
            $table->foreignId('customer_id')->nullable()->constrained()->nullOnDelete();
            $table->string('customer_name')->nullable();
            $table->string('customer_phone', 32)->nullable();
            $table->string('delivery_address')->nullable();
            $table->text('note')->nullable();
            $table->char('currency', 3);
            $table->bigInteger('subtotal_minor');
            $table->bigInteger('discount_minor')->default(0);
            $table->bigInteger('tax_minor')->default(0);
            $table->bigInteger('total_minor');
            $table->bigInteger('cost_total_minor')->default(0);
            $table->bigInteger('paid_minor')->default(0);
            $table->bigInteger('refunded_minor')->default(0);
            $table->decimal('exchange_rate', 14, 4); // KHR per USD at order time
            $table->string('idempotency_key', 64)->nullable();
            $table->char('tracking_token', 32)->unique();
            $table->foreignId('placed_by')->nullable()->constrained('users')->nullOnDelete();
            $table->foreignId('cash_session_id')->nullable()->constrained()->nullOnDelete();
            $table->timestamp('accepted_at')->nullable();
            $table->timestamp('completed_at')->nullable();
            $table->timestamp('cancelled_at')->nullable();
            $table->string('cancel_reason')->nullable();
            $table->timestamp('stock_deducted_at')->nullable();
            $table->timestamps();
            $table->unique(['business_id', 'number']);
            $table->unique(['business_id', 'idempotency_key']);
            $table->index(['business_id', 'status', 'created_at']);
            $table->index(['business_id', 'completed_at']);
        });

        Schema::create('order_items', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_id')->constrained()->cascadeOnDelete();
            $table->foreignId('order_id')->constrained()->cascadeOnDelete();
            $table->foreignId('product_id')->nullable()->constrained()->nullOnDelete();
            $table->foreignId('product_variant_id')->nullable()->constrained()->nullOnDelete();
            $table->string('name_en');
            $table->string('name_km')->nullable();
            $table->string('variant_name')->nullable();
            $table->integer('quantity');
            $table->bigInteger('base_price_minor');
            $table->bigInteger('unit_price_minor'); // base + modifier deltas
            $table->bigInteger('unit_cost_minor')->default(0);
            $table->bigInteger('line_total_minor');
            $table->boolean('track_stock')->default(false);
            $table->string('note')->nullable();
            $table->timestamps();
            $table->index(['business_id', 'product_id']);
        });

        Schema::create('order_item_modifiers', function (Blueprint $table) {
            $table->id();
            $table->foreignId('order_item_id')->constrained()->cascadeOnDelete();
            $table->foreignId('modifier_option_id')->nullable()->constrained()->nullOnDelete();
            $table->string('group_name');
            $table->string('option_name_en');
            $table->string('option_name_km')->nullable();
            $table->bigInteger('price_delta_minor');
        });

        Schema::create('order_status_histories', function (Blueprint $table) {
            $table->id();
            $table->foreignId('order_id')->constrained()->cascadeOnDelete();
            $table->string('from_status', 16)->nullable();
            $table->string('to_status', 16);
            $table->foreignId('user_id')->nullable()->constrained()->nullOnDelete();
            $table->string('note')->nullable();
            $table->timestamp('created_at')->useCurrent();
        });

        Schema::create('customer_debts', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_id')->constrained()->cascadeOnDelete();
            $table->foreignId('customer_id')->constrained()->restrictOnDelete();
            $table->foreignId('order_id')->nullable()->constrained()->nullOnDelete();
            $table->string('origin', 16); // sale | manual (opening balance, not revenue)
            $table->bigInteger('amount_minor');
            $table->bigInteger('paid_minor')->default(0);
            $table->date('due_date')->nullable();
            $table->string('status', 16)->default('open'); // open | paid | written_off
            $table->string('note')->nullable();
            $table->foreignId('created_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamps();
            $table->index(['business_id', 'status', 'due_date']);
        });

        Schema::create('debt_payments', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_id')->constrained()->cascadeOnDelete();
            $table->foreignId('customer_debt_id')->constrained()->restrictOnDelete();
            $table->char('currency', 3);
            $table->bigInteger('tendered_minor'); // in `currency`
            $table->bigInteger('amount_minor');   // base currency applied to the debt
            $table->decimal('exchange_rate', 14, 4);
            $table->string('method', 24);
            $table->foreignId('received_by')->nullable()->constrained('users')->nullOnDelete();
            $table->foreignId('cash_session_id')->nullable()->constrained()->nullOnDelete();
            $table->timestamp('paid_at');
            $table->string('note')->nullable();
            $table->timestamps();
        });

        // ---------- Payments / refunds ----------
        Schema::create('payments', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_id')->constrained()->cascadeOnDelete();
            $table->foreignId('order_id')->constrained()->restrictOnDelete();
            $table->string('method', 24); // cash | khqr | aba_payway | bank_transfer | card
            $table->string('status', 16); // pending | verified | failed | cancelled
            $table->char('currency', 3);
            $table->bigInteger('tendered_minor'); // in `currency`
            $table->bigInteger('amount_minor');   // base currency
            $table->decimal('exchange_rate', 14, 4);
            $table->string('provider', 32)->nullable();
            $table->string('provider_reference', 128)->nullable();
            $table->string('verification', 24)->nullable(); // staff_cash | provider_webhook | manual_review
            $table->foreignId('received_by')->nullable()->constrained('users')->nullOnDelete();
            $table->foreignId('verified_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamp('verified_at')->nullable();
            $table->foreignId('cash_session_id')->nullable()->constrained()->nullOnDelete();
            $table->timestamps();
            $table->index(['business_id', 'status', 'created_at']);
            $table->unique(['provider', 'provider_reference']);
        });

        Schema::create('refunds', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_id')->constrained()->cascadeOnDelete();
            $table->foreignId('order_id')->constrained()->restrictOnDelete();
            $table->bigInteger('amount_minor');
            $table->bigInteger('cost_reversed_minor')->default(0);
            $table->string('method', 24)->default('cash');
            $table->string('reason');
            $table->boolean('restocked')->default(false);
            $table->foreignId('user_id')->nullable()->constrained()->nullOnDelete();
            $table->foreignId('cash_session_id')->nullable()->constrained()->nullOnDelete();
            $table->timestamps();
            $table->index(['business_id', 'created_at']);
        });

        // ---------- Expenses ----------
        Schema::create('expense_categories', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_id')->constrained()->cascadeOnDelete();
            $table->string('name_en');
            $table->string('name_km')->nullable();
            $table->timestamps();
        });

        Schema::create('expenses', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_id')->constrained()->cascadeOnDelete();
            $table->foreignId('branch_id')->nullable()->constrained()->nullOnDelete();
            $table->foreignId('expense_category_id')->nullable()->constrained()->nullOnDelete();
            $table->char('currency', 3);
            $table->bigInteger('amount_minor');      // in `currency`
            $table->bigInteger('base_amount_minor'); // base currency
            $table->decimal('exchange_rate', 14, 4);
            $table->date('spent_on');
            $table->string('description')->nullable();
            $table->string('receipt_path')->nullable(); // private disk
            $table->boolean('paid_from_cash_drawer')->default(false);
            $table->foreignId('user_id')->nullable()->constrained()->nullOnDelete();
            $table->foreignId('cash_session_id')->nullable()->constrained()->nullOnDelete();
            $table->timestamp('voided_at')->nullable();
            $table->string('void_reason')->nullable();
            $table->timestamps();
            $table->index(['business_id', 'spent_on']);
        });

        Schema::create('exchange_rates', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_id')->constrained()->cascadeOnDelete();
            $table->decimal('khr_per_usd', 14, 4);
            $table->timestamp('effective_at');
            $table->foreignId('set_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamps();
            $table->index(['business_id', 'effective_at']);
        });

        // Append-only cash ledger used for cash-flow reporting.
        Schema::create('financial_transactions', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_id')->constrained()->cascadeOnDelete();
            $table->foreignId('branch_id')->nullable()->constrained()->nullOnDelete();
            $table->string('direction', 3); // in | out
            $table->string('type', 24); // order_payment | debt_payment | refund | expense | purchase | expense_void
            $table->string('method', 24)->nullable();
            $table->bigInteger('amount_minor'); // base currency, always positive
            $table->string('reference_type', 40);
            $table->unsignedBigInteger('reference_id');
            $table->foreignId('user_id')->nullable()->constrained()->nullOnDelete();
            $table->timestamp('occurred_at');
            $table->timestamp('created_at')->useCurrent();
            $table->index(['business_id', 'occurred_at']);
        });

        // ---------- Appointments (service businesses) ----------
        Schema::create('appointments', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_id')->constrained()->cascadeOnDelete();
            $table->foreignId('branch_id')->nullable()->constrained()->nullOnDelete();
            $table->foreignId('customer_id')->nullable()->constrained()->nullOnDelete();
            $table->foreignId('product_id')->nullable()->constrained()->nullOnDelete(); // service
            $table->foreignId('membership_id')->nullable()->constrained()->nullOnDelete(); // assigned staff
            $table->string('customer_name')->nullable();
            $table->string('customer_phone', 32)->nullable();
            $table->timestamp('starts_at');
            $table->unsignedSmallInteger('duration_minutes');
            $table->string('status', 16)->default('booked'); // booked | completed | cancelled | no_show
            $table->string('note')->nullable();
            $table->timestamps();
            $table->index(['business_id', 'starts_at']);
        });

        // ---------- AI ----------
        Schema::create('ai_conversations', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_id')->nullable()->constrained()->cascadeOnDelete();
            $table->foreignId('user_id')->nullable()->constrained()->cascadeOnDelete();
            $table->string('scope', 16); // business | demo
            $table->string('title')->nullable();
            $table->timestamps();
        });

        Schema::create('ai_messages', function (Blueprint $table) {
            $table->id();
            $table->foreignId('ai_conversation_id')->constrained()->cascadeOnDelete();
            $table->string('role', 16); // user | assistant
            $table->text('content');
            $table->json('meta')->nullable(); // tools used, source (provider|offline)
            $table->timestamp('created_at')->useCurrent();
        });

        Schema::create('ai_usage_records', function (Blueprint $table) {
            $table->id();
            $table->foreignId('business_id')->nullable()->constrained()->nullOnDelete();
            $table->foreignId('user_id')->nullable()->constrained()->nullOnDelete();
            $table->string('scope', 16); // business | demo
            $table->string('provider', 24);
            $table->string('model', 96)->nullable();
            $table->unsignedInteger('prompt_tokens')->default(0);
            $table->unsignedInteger('completion_tokens')->default(0);
            $table->string('status', 16); // ok | fallback | error | limited
            $table->string('error_code', 64)->nullable();
            $table->unsignedInteger('latency_ms')->default(0);
            $table->timestamp('created_at')->useCurrent();
            $table->index(['business_id', 'created_at']);
            $table->index(['scope', 'created_at']);
        });
    }

    public function down(): void
    {
        foreach (['ai_usage_records', 'ai_messages', 'ai_conversations', 'appointments', 'financial_transactions',
            'exchange_rates', 'expenses', 'expense_categories', 'refunds', 'payments', 'debt_payments', 'customer_debts',
            'order_status_histories', 'order_item_modifiers', 'order_items', 'orders', 'cash_sessions', 'dining_tables',
            'customers', 'inventory_movements', 'stock_transfers', 'purchase_items', 'purchases', 'suppliers',
            'stock_levels', 'modifier_group_product', 'modifier_options', 'modifier_groups', 'product_variants',
            'products', 'product_categories'] as $t) {
            Schema::dropIfExists($t);
        }
    }
};
