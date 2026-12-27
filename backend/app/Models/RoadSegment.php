<?php

namespace App\Models;

use App\Enums\FloodStatus;
use App\Enums\RoadStatus;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;

class RoadSegment extends Model
{
    protected $fillable = ['name', 'description', 'geometry', 'sensor_id', 'unsafe_at'];

    protected $attributes = ['unsafe_at' => 'alert', 'status' => 'unknown', 'is_demo' => false];

    protected function casts(): array
    {
        return ['geometry' => 'array', 'unsafe_at' => FloodStatus::class, 'status' => RoadStatus::class, 'is_demo' => 'boolean'];
    }

    public function sensor(): BelongsTo
    {
        return $this->belongsTo(Sensor::class);
    }

    public function reports(): HasMany
    {
        return $this->hasMany(RoadReport::class);
    }

    public function latestReport(): HasOne
    {
        return $this->hasOne(RoadReport::class)->latestOfMany();
    }

    public function statusLogs(): HasMany
    {
        return $this->hasMany(RoadStatusLog::class);
    }

    public function alternatives(): HasMany
    {
        return $this->hasMany(AlternativeRoute::class);
    }

    /** Everything needed to evaluate a road without a query per road. */
    public function scopeWithEvidence(Builder $query): void
    {
        $query->with(['sensor.latestReading', 'sensor.threshold', 'latestReport']);
    }
}
