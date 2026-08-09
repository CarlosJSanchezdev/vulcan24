<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('rates', function (Blueprint $table) {
            $table->id();
            $table->foreignId('service_id')->constrained()->onDelete('cascade');
            $table->decimal('base_price', 10, 2);
            $table->decimal('per_km_price', 10, 2)->default(0);
            $table->decimal('per_hour_price', 10, 2)->default(0);
            $table->decimal('night_surcharge_pct', 5, 2)->default(0);
            $table->decimal('weekend_surcharge_pct', 5, 2)->default(0);
            $table->boolean('active')->default(true);
            $table->date('effective_from')->nullable();
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('rates');
    }
};
