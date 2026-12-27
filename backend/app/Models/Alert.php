<?php

namespace App\Models;

use App\Enums\FloodStatus;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class Alert extends Model
{
    public const SOURCE_SENSOR = 'sensor';

    public const SOURCE_MANUAL = 'manual';

    protected $fillable = ['sensor_id', 'created_by', 'level', 'source', 'title', 'message', 'is_demo', 'started_at', 'resolved_at'];

    protected function casts(): array
    {
        return ['level' => FloodStatus::class, 'is_demo' => 'boolean', 'started_at' => 'datetime', 'resolved_at' => 'datetime'];
    }

    public function sensor(): BelongsTo
    {
        return $this->belongsTo(Sensor::class);
    }

    public function scopeActive(Builder $query): void
    {
        $query->whereNull('resolved_at');
    }
}
