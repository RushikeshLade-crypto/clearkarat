<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('karigar_links', function (Blueprint $table) {
            $table->id();
            $table->foreignId('jeweller_id')->constrained('users')->cascadeOnDelete();
            $table->foreignId('karigar_id')->constrained('users')->cascadeOnDelete();
            $table->string('status', 20)->default('active');
            $table->decimal('default_wastage_percent', 5, 2)->default(0);
            $table->timestamps();
            $table->unique(['jeweller_id', 'karigar_id']);
        });

        Schema::create('job_orders', function (Blueprint $table) {
            $table->id();
            $table->string('code', 20)->unique();
            $table->foreignId('jeweller_id')->constrained('users');
            $table->foreignId('karigar_id')->constrained('users');
            $table->string('customer_name');
            $table->string('customer_phone', 20)->nullable();
            $table->string('item_description');
            $table->string('occasion', 40)->nullable();          // wedding, engagement, ...
            $table->date('due_date')->nullable();
            $table->decimal('agreed_wastage_percent', 5, 2)->default(0); // fixed upfront
            $table->unsignedBigInteger('expected_weight_mg')->nullable();
            $table->string('status', 20)->default('open');        // open | completed | cancelled
            $table->timestamp('completed_at')->nullable();
            $table->timestamps();
            $table->index(['jeweller_id', 'status']);
            $table->index(['karigar_id', 'status']);
        });

        Schema::create('gold_transactions', function (Blueprint $table) {
            $table->id();
            $table->string('code', 24)->unique();
            $table->uuid('client_uuid')->nullable();               // idempotency for offline sync
            $table->foreignId('jeweller_id')->constrained('users');
            $table->foreignId('karigar_id')->constrained('users');
            $table->foreignId('job_order_id')->nullable()->constrained('job_orders');
            $table->string('type', 12);                            // issue | return | reversal
            $table->string('status', 12)->default('pending');      // draft | pending | approved | rejected
            $table->unsignedBigInteger('gross_mg');
            $table->unsignedSmallInteger('fineness');
            $table->unsignedBigInteger('fine_mg');
            $table->unsignedBigInteger('wastage_mg')->default(0);
            $table->unsignedBigInteger('allowed_wastage_mg')->default(0);
            $table->bigInteger('balance_effect_mg');               // + karigar holds more, - less
            $table->text('notes')->nullable();
            $table->string('source', 12)->default('manual');       // manual | voice | image | scan | sync
            $table->foreignId('reverses_id')->nullable()->constrained('gold_transactions');
            $table->foreignId('amends_id')->nullable()->constrained('gold_transactions');
            $table->foreignId('superseded_by_id')->nullable()->constrained('gold_transactions');
            $table->foreignId('created_by')->constrained('users');
            $table->foreignId('approved_by')->nullable()->constrained('users');
            $table->timestamp('approved_at')->nullable();
            $table->string('rejected_reason')->nullable();
            $table->unsignedInteger('sequence')->nullable();       // position in the pair's chain
            $table->char('prev_hash', 64)->nullable();
            $table->char('entry_hash', 64)->nullable();
            $table->string('qr_token', 40)->unique();
            $table->timestamps();

            $table->unique(['created_by', 'client_uuid']);
            $table->unique(['jeweller_id', 'karigar_id', 'sequence']);
            $table->index(['jeweller_id', 'karigar_id', 'status']);
            $table->index(['karigar_id', 'status']);
        });

        Schema::create('amendment_requests', function (Blueprint $table) {
            $table->id();
            $table->foreignId('gold_transaction_id')->constrained('gold_transactions');
            $table->foreignId('requested_by')->constrained('users');
            $table->string('reason');
            $table->json('proposed');
            $table->string('status', 12)->default('pending'); // pending | approved | rejected
            $table->foreignId('resolved_by')->nullable()->constrained('users');
            $table->timestamp('resolved_at')->nullable();
            $table->string('rejection_reason')->nullable();
            $table->foreignId('reversal_id')->nullable()->constrained('gold_transactions');
            $table->foreignId('correction_id')->nullable()->constrained('gold_transactions');
            $table->timestamps();
        });

        Schema::create('app_notifications', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained('users')->cascadeOnDelete();
            $table->string('title');
            $table->string('body');
            $table->json('data')->nullable();
            $table->timestamp('read_at')->nullable();
            $table->timestamps();
            $table->index(['user_id', 'read_at']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('app_notifications');
        Schema::dropIfExists('amendment_requests');
        Schema::dropIfExists('gold_transactions');
        Schema::dropIfExists('job_orders');
        Schema::dropIfExists('karigar_links');
    }
};
