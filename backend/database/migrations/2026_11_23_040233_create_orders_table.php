<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Run the migrations.
     */
    public function up(): void
    {
        Schema::create('orders', function (Blueprint $table) {
            $table->id();
            $table->foreignId('outlet_id')
                ->constrained('outlets')
                ->restrictOnDelete();
            $table->foreignId('customer_id')
                ->constrained('users')
                ->restrictOnDelete();
            $table->char('pickup_code', 6);
            $table->date('pickup_date');
            $table->enum('status', [
                'MENUNGGU',
                'DIPROSES',
                'SIAP_DIAMBIL',
                'SELESAI',
                'DIBATALKAN',
            ])->default('MENUNGGU');
            $table->unsignedInteger('total_amount');
            $table->text('customer_note')->nullable();
            $table->string('cancel_reason')->nullable();
            $table->timestamp('cancelled_at')->nullable();
            $table->timestamps();

            $table->unique(['pickup_date', 'pickup_code'], 'uq_orders_pickup_date_code');
            $table->index(['outlet_id', 'status', 'created_at'], 'idx_orders_outlet_status_created');
            $table->index(['customer_id', 'created_at'], 'idx_orders_customer_created');
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('orders');
    }
};
