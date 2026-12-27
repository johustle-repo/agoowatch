<?php

namespace App\Models;

use App\Enums\RoadStatus;
use Illuminate\Database\Eloquent\Model;

class RoadStatusLog extends Model
{
    public $timestamps = false;

    protected $fillable = ['status', 'reason', 'created_at'];

    protected function casts(): array
    {
        return ['status' => RoadStatus::class, 'created_at' => 'datetime'];
    }
}
