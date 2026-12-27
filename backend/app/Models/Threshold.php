<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class Threshold extends Model
{
    protected $fillable = ['sensor_id', 'alert_level_cm', 'critical_level_cm'];

    protected function casts(): array
    {
        return ['alert_level_cm' => 'float', 'critical_level_cm' => 'float'];
    }
}
