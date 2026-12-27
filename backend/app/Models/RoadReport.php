<?php

namespace App\Models;

use App\Enums\RoadCondition;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class RoadReport extends Model
{
    protected $fillable = ['user_id', 'condition', 'note'];

    protected function casts(): array
    {
        return ['condition' => RoadCondition::class];
    }

    public function road(): BelongsTo
    {
        return $this->belongsTo(RoadSegment::class, 'road_segment_id');
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
