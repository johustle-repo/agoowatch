<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('sensors', function (Blueprint $table) {
            $table->string('firebase_device', 100)->nullable()->unique();
            // Key of the last history entry read, so each run continues where the previous one stopped.
            $table->string('firebase_cursor', 100)->nullable();
        });

        Schema::table('sensor_readings', function (Blueprint $table) {
            // Null for devices that report a flood state from switches instead of a measured level.
            $table->decimal('water_level_cm', 8, 2)->nullable()->change();
            $table->string('device_state', 40)->nullable();
            $table->decimal('temperature_c', 5, 2)->nullable();
            $table->decimal('humidity_percent', 5, 2)->nullable();
            $table->string('rain', 40)->nullable();
            $table->string('wind_direction', 40)->nullable();
            // As sent by the device, which does not state a unit in its data.
            $table->decimal('wind_speed', 6, 2)->nullable();
        });
    }

    public function down(): void
    {
        // water_level_cm stays nullable, because state-only readings have no level to restore.
        Schema::table('sensor_readings', fn (Blueprint $table) => $table->dropColumn(['device_state', 'temperature_c', 'humidity_percent', 'rain', 'wind_direction', 'wind_speed']));
        Schema::table('sensors', function (Blueprint $table) {
            $table->dropUnique(['firebase_device']);
            $table->dropColumn(['firebase_device', 'firebase_cursor']);
        });
    }
};
