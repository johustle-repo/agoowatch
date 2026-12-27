<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;

class Sensor extends Model
{
    protected $fillable = ['code', 'name', 'description', 'latitude', 'longitude', 'is_active', 'firebase_device'];

    protected $hidden = ['device_key_hash'];

    protected $attributes = ['is_active' => true, 'is_demo' => false];

    protected function casts(): array
    {
        return ['latitude' => 'float', 'longitude' => 'float', 'is_active' => 'boolean', 'is_demo' => 'boolean', 'last_seen_at' => 'datetime'];
    }

    public function readings(): HasMany
    {
        return $this->hasMany(SensorReading::class);
    }

    public function latestReading(): HasOne
    {
        return $this->hasOne(SensorReading::class)->ofMany('recorded_at', 'max');
    }

    public function threshold(): HasOne
    {
        return $this->hasOne(Threshold::class);
    }

    public function roads(): HasMany
    {
        return $this->hasMany(RoadSegment::class);
    }

    protected static function booted(): void
    {
        // A different device has a different history, so start reading it from the beginning.
        static::updating(function (Sensor $sensor) {
            if ($sensor->isDirty('firebase_device')) {
                $sensor->firebase_cursor = null;
            }
        });
    }

    public function scopeActive(Builder $query): void
    {
        $query->where('is_active', true);
    }

    /** Replaces the device key. The plain key is returned once and never stored. */
    public function issueDeviceKey(): string
    {
        $key = 'agw_'.bin2hex(random_bytes(24));
        $this->forceFill(['device_key_hash' => hash('sha256', $key)])->save();

        return $key;
    }
}
