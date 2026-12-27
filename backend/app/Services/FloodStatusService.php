<?php

namespace App\Services;

use App\Enums\FloodStatus;
use App\Models\Alert;
use App\Models\Sensor;
use App\Models\SensorReading;
use App\Models\Threshold;
use Carbon\CarbonInterface;
use Illuminate\Support\Facades\DB;

class FloodStatusService
{
    private Threshold|false|null $default = false;

    public function thresholdFor(Sensor $sensor): ?Threshold
    {
        if ($sensor->threshold) {
            return $sensor->threshold;
        }
        if ($this->default === false) {
            $this->default = Threshold::whereNull('sensor_id')->first();
        }

        return $this->default;
    }

    public function classify(Sensor $sensor, float $levelCm): FloodStatus
    {
        $threshold = $this->thresholdFor($sensor);

        return match (true) {
            $threshold === null => FloodStatus::Unclassified,
            $levelCm >= $threshold->critical_level_cm => FloodStatus::Critical,
            $levelCm >= $threshold->alert_level_cm => FloodStatus::Alert,
            default => FloodStatus::Normal,
        };
    }

    /** Devices with flood switches send a state, not a level, so thresholds do not apply to them. */
    public function classifyReading(Sensor $sensor, SensorReading $reading): FloodStatus
    {
        return $reading->water_level_cm === null ? $reading->status : $this->classify($sensor, $reading->water_level_cm);
    }

    public function isStale(?SensorReading $reading): bool
    {
        return $reading === null || $reading->recorded_at->lt(now()->subMinutes(config('agoowatch.stale_minutes')));
    }

    /** An old hazard stays a hazard; an old Normal becomes Unknown. */
    public function current(Sensor $sensor): FloodStatus
    {
        $reading = $sensor->latestReading;
        if ($reading === null) {
            return FloodStatus::Unknown;
        }
        $status = $this->classifyReading($sensor, $reading);
        if ($status === FloodStatus::Unknown) {
            // A faulty reading cannot clear a hazard, so an open sensor alert still counts.
            return $this->openAlert($sensor)?->level ?? $status;
        }

        return $this->isStale($reading) && ! $status->isHazard() ? FloodStatus::Unknown : $status;
    }

    /** @return array{0: SensorReading, 1: bool} the reading, and whether it is new */
    public function record(Sensor $sensor, float $levelCm, CarbonInterface $recordedAt): array
    {
        return DB::transaction(function () use ($sensor, $levelCm, $recordedAt) {
            // Serialises readings per sensor so concurrent posts cannot open two alerts.
            $sensor = Sensor::with('threshold')->lockForUpdate()->findOrFail($sensor->id);
            $recordedAt = $recordedAt->utc()->startOfSecond();

            $reading = $sensor->readings()->firstOrCreate(
                ['recorded_at' => $recordedAt],
                ['water_level_cm' => $levelCm, 'status' => $this->classify($sensor, $levelCm), 'is_demo' => $sensor->is_demo],
            );
            $sensor->forceFill(['last_seen_at' => now()])->save();

            if ($reading->wasRecentlyCreated) {
                $this->refresh($sensor);
            }

            return [$reading, $reading->wasRecentlyCreated];
        });
    }

    /** Brings the sensor's alert and its roads in line with the newest reading and thresholds. */
    public function refresh(Sensor $sensor): void
    {
        $sensor->unsetRelations();
        $this->syncAlert($sensor);
        app(RoadStatusService::class)->syncMany($sensor->roads()->withEvidence()->get());
    }

    private function openAlert(Sensor $sensor): ?Alert
    {
        return Alert::active()->where('sensor_id', $sensor->id)->where('source', Alert::SOURCE_SENSOR)->first();
    }

    private function syncAlert(Sensor $sensor): void
    {
        $reading = $sensor->latestReading;
        if ($reading === null) {
            return;
        }
        $status = $this->classifyReading($sensor, $reading);
        // Without a threshold, or with a sensor fault, there is no basis to clear an existing alert.
        if ($status === FloodStatus::Unclassified || $status === FloodStatus::Unknown) {
            return;
        }
        $open = $this->openAlert($sensor);
        if ($open?->level === $status) {
            return;
        }
        $open?->update(['resolved_at' => now()]);
        if (! $status->isHazard()) {
            return;
        }
        Alert::create([
            'sensor_id' => $sensor->id,
            'level' => $status,
            'source' => Alert::SOURCE_SENSOR,
            'title' => "{$status->label()} water level at {$sensor->name}",
            'message' => $reading->water_level_cm === null ? "The flood switches on sensor {$sensor->code} reported {$reading->device_state}." : sprintf(
                '%sSensor %s recorded %s cm, which reaches its %s threshold.',
                $sensor->is_demo ? 'DEMO DATA. ' : '', $sensor->code, $reading->water_level_cm, $status->label(),
            ),
            'is_demo' => $sensor->is_demo,
            'started_at' => $reading->recorded_at,
        ]);
    }
}
