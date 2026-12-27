<?php

namespace App\Models;

use App\Enums\FloodStatus;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class SensorReading extends Model
{
    protected $fillable = ['water_level_cm', 'status', 'recorded_at', 'is_demo', 'device_state', 'temperature_c', 'humidity_percent', 'rain', 'wind_direction', 'wind_speed'];

    protected function casts(): array
    {
        return ['water_level_cm' => 'float', 'temperature_c' => 'float', 'humidity_percent' => 'float', 'wind_speed' => 'float', 'status' => FloodStatus::class, 'recorded_at' => 'datetime', 'is_demo' => 'boolean'];
    }

    /** The level in words: a measured height, or what the device's flood switches reported. */
    public function levelLabel(): string
    {
        return match (true) {
            $this->water_level_cm !== null => "{$this->water_level_cm} cm",
            $this->status === FloodStatus::Unknown => 'Sensor fault',
            default => ucfirst(strtolower((string) $this->device_state)),
        };
    }

    /** How many of the device's four flood switches are wet. Null when unknown or not a switch device. */
    public function switchesWet(): ?int
    {
        return ['NO FLOOD' => 0, 'NORMAL' => 1, 'WARNING' => 2, 'CRITICAL' => 3, 'DANGER' => 4][strtoupper((string) $this->device_state)] ?? null;
    }

    public function sensor(): BelongsTo
    {
        return $this->belongsTo(Sensor::class);
    }
}
