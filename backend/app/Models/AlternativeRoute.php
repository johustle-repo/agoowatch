<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;

class AlternativeRoute extends Model
{
    protected $fillable = ['road_segment_id', 'name'];

    protected function casts(): array
    {
        return ['verified_at' => 'datetime'];
    }

    public function road(): BelongsTo
    {
        return $this->belongsTo(RoadSegment::class, 'road_segment_id');
    }

    public function segments(): BelongsToMany
    {
        return $this->belongsToMany(RoadSegment::class, 'alternative_route_segments')->withPivot('position')->orderByPivot('position');
    }

    public function clearVerification(): void
    {
        $this->forceFill(['verified_at' => null, 'verified_by' => null])->save();
    }
}
