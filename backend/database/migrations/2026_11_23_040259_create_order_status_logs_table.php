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
        Schema::create('order_status_logs', function (Blueprint $table) {
            $table->id();
            $table->foreignId('order_id')
                ->constrained('orders')
                ->cascadeOnDelete();
            $table->enum('from_status', [
                'MENUNGGU',
                'DIPROSES',
                'SIAP_DIAMBIL',
                'SELESAI',
                'DIBATALKAN',
            ])->nullable();
            $table->enum('to_status', [
                'MENUNGGU',
                'DIPROSES',
                'SIAP_DIAMBIL',
                'SELESAI',
                'DIBATALKAN',
            ]);
            $table->foreignId('changed_by_user_id')
                ->constrained('users')
                ->restrictOnDelete();
            $table->timestamp('changed_at')->useCurrent();

            $table->index(['order_id', 'changed_at']);
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('order_status_logs');
    }
};
