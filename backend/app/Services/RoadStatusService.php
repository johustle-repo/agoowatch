<?php

namespace App\Services;

use App\Enums\FloodStatus;
use App\Enums\RoadCondition;
use App\Enums\RoadStatus;
use App\Models\RoadSegment;

class RoadStatusService
{
    public function __construct(private FloodStatusService $flood) {}

    /** The most cautious evidence wins. Missing evidence is Unknown, never clear. */
    public function evaluate(RoadSegment $road): RoadEvaluation
    {
        $report = $road->latestReport;
        $sensor = $road->sensor?->is_active ? $road->sensor : null;
        $reading = $sensor?->latestReading;
        $level = $sensor ? $this->flood->current($sensor) : FloodStatus::Unknown;

        if ($report?->condition === RoadCondition::Impassable) {
            return new RoadEvaluation(RoadStatus::Impassable, 'Staff reported this road as impassable.', asOf: $report->created_at);
        }
        if ($level->reaches($road->unsafe_at)) {
            $old = $this->flood->isStale($reading) ? ' The reading is out of date and no newer one has cleared it.' : '';

            return new RoadEvaluation(
                RoadStatus::PotentiallyUnsafe,
                "Sensor {$sensor->code} is at {$level->label()} level.{$old}",
                asOf: $reading->recorded_at,
            );
        }
        if ($report?->condition === RoadCondition::Caution) {
            return new RoadEvaluation(RoadStatus::PotentiallyUnsafe, 'Staff advised caution on this road.', asOf: $report->created_at);
        }
        if ($report?->condition === RoadCondition::Passable
            && $report->created_at->gt(now()->subHours(config('agoowatch.passable_report_hours')))) {
            return new RoadEvaluation(RoadStatus::Clear, 'Staff recently reported this road as passable.', ! $level->isHazard(), $report->created_at);
        }

        return match ($level) {
            FloodStatus::Normal => new RoadEvaluation(RoadStatus::Clear, "Sensor {$sensor->code} is at Normal level.", true, $reading->recorded_at),
            FloodStatus::Alert => new RoadEvaluation(RoadStatus::Clear, "Sensor {$sensor->code} is at Alert level, below this road's Critical limit.", false, $reading->recorded_at),
            FloodStatus::Unclassified => new RoadEvaluation(RoadStatus::Unknown, 'The related sensor has no flood threshold configured.', asOf: $reading->recorded_at),
            default => new RoadEvaluation(RoadStatus::Unknown, 'There is no recent sensor reading or staff report for this road.', asOf: $reading?->recorded_at),
        };
    }

    /** @param iterable<RoadSegment> $roads */
    public function syncMany(iterable $roads): void
    {
        foreach ($roads as $road) {
            $result = $this->evaluate($road);
            if ($road->status !== $result->status) {
                $road->forceFill(['status' => $result->status])->save();
                $road->statusLogs()->create(['status' => $result->status, 'reason' => $result->reason, 'created_at' => now()]);
            }
        }
    }

    public function sync(RoadSegment $road): void
    {
        $this->syncMany(RoadSegment::withEvidence()->whereKey($road->id)->get());
    }
}
