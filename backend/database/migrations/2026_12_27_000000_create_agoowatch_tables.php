<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('sensors', function (Blueprint $table) {
            $table->id();
            $table->string('code', 50)->unique();
            $table->string('name', 120);
            $table->string('description', 500)->nullable();
            $table->decimal('latitude', 10, 7);
            $table->decimal('longitude', 10, 7);
            $table->boolean('is_active')->default(true);
            $table->boolean('is_demo')->default(false);
            $table->char('device_key_hash', 64)->nullable()->unique();
            $table->dateTime('last_seen_at')->nullable();
            $table->timestamps();
        });

        // sensor_id null is the default used by sensors without their own threshold.
        Schema::create('thresholds', function (Blueprint $table) {
            $table->id();
            $table->foreignId('sensor_id')->nullable()->unique()->constrained()->cascadeOnDelete();
            $table->decimal('alert_level_cm', 8, 2);
            $table->decimal('critical_level_cm', 8, 2);
            $table->timestamps();
        });

        Schema::create('sensor_readings', function (Blueprint $table) {
            $table->id();
            $table->foreignId('sensor_id')->constrained()->cascadeOnDelete();
            $table->decimal('water_level_cm', 8, 2);
            $table->string('status', 20);
            $table->dateTime('recorded_at');
            $table->boolean('is_demo')->default(false);
            $table->timestamps();
            $table->unique(['sensor_id', 'recorded_at']);
        });

        Schema::create('road_segments', function (Blueprint $table) {
            $table->id();
            $table->string('name', 120);
            $table->string('description', 500)->nullable();
            $table->json('geometry');
            $table->foreignId('sensor_id')->nullable()->constrained()->nullOnDelete();
            $table->string('unsafe_at', 20)->default('alert');
            $table->string('status', 30)->default('unknown');
            $table->boolean('is_demo')->default(false);
            $table->timestamps();
        });

        Schema::create('road_reports', function (Blueprint $table) {
            $table->id();
            $table->foreignId('road_segment_id')->constrained()->cascadeOnDelete();
            $table->foreignId('user_id')->nullable()->constrained()->nullOnDelete();
            $table->string('condition', 20);
            $table->string('note', 500)->nullable();
            $table->timestamps();
        });

        Schema::create('road_status_logs', function (Blueprint $table) {
            $table->id();
            $table->foreignId('road_segment_id')->constrained()->cascadeOnDelete();
            $table->string('status', 30);
            $table->string('reason', 300);
            $table->dateTime('created_at');
        });

        Schema::create('alternative_routes', function (Blueprint $table) {
            $table->id();
            $table->foreignId('road_segment_id')->constrained()->cascadeOnDelete();
            $table->string('name', 120);
            $table->foreignId('verified_by')->nullable()->constrained('users')->nullOnDelete();
            $table->dateTime('verified_at')->nullable();
            $table->timestamps();
        });

        Schema::create('alternative_route_segments', function (Blueprint $table) {
            $table->id();
            $table->foreignId('alternative_route_id')->constrained()->cascadeOnDelete();
            // Deleting a road used by a route is refused, so a route can never lose a link.
            $table->foreignId('road_segment_id')->constrained()->restrictOnDelete();
            $table->unsignedSmallInteger('position');
            $table->unique(['alternative_route_id', 'position'], 'alt_route_position_unique');
        });

        Schema::create('alerts', function (Blueprint $table) {
            $table->id();
            $table->foreignId('sensor_id')->nullable()->constrained()->nullOnDelete();
            $table->foreignId('created_by')->nullable()->constrained('users')->nullOnDelete();
            $table->string('level', 20);
            $table->string('source', 20);
            $table->string('title', 160);
            $table->string('message', 1000);
            $table->boolean('is_demo')->default(false);
            $table->dateTime('started_at')->index();
            $table->dateTime('resolved_at')->nullable()->index();
            $table->timestamps();
        });
    }

    public function down(): void
    {
        foreach (['alerts', 'alternative_route_segments', 'alternative_routes', 'road_status_logs', 'road_reports', 'road_segments', 'sensor_readings', 'thresholds', 'sensors'] as $table) {
            Schema::dropIfExists($table);
        }
    }
};
