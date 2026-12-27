<?php

namespace App\Services;

use App\Enums\FloodStatus;
use App\Models\Alert;
use App\Models\RoadReport;
use App\Models\RoadSegment;
use App\Models\Sensor;
use App\Models\SensorReading;

/** The one public representation of each record, shared by the API and the web pages. */
class Presenter
{
    public function __construct(private FloodStatusService $flood, private RoadStatusService $roads) {}

    public function sensor(Sensor $sensor): array
    {
        $status = $this->flood->current($sensor);
        // Centimetre thresholds mean nothing for a sensor that only reports switch states.
        $switches = $sensor->latestReading ? $sensor->latestReading->water_level_cm === null : $sensor->firebase_device !== null;
        $threshold = $switches ? null : $this->flood->thresholdFor($sensor);

        return [
            'id' => $sensor->id,
            'code' => $sensor->code,
            'name' => $sensor->name,
            'description' => $sensor->description,
            'latitude' => $sensor->latitude,
            'longitude' => $sensor->longitude,
            'is_demo' => $sensor->is_demo,
            'status' => $status->value,
            'status_label' => $status->label(),
            'uses_flood_switches' => $switches,
            'is_stale' => $this->flood->isStale($sensor->latestReading),
            'threshold' => $threshold ? ['alert_level_cm' => $threshold->alert_level_cm, 'critical_level_cm' => $threshold->critical_level_cm] : null,
            'latest_reading' => $sensor->latestReading ? $this->reading($sensor->latestReading) : null,
        ];
    }

    public function reading(SensorReading $reading): array
    {
        return [
            'id' => $reading->id,
            'water_level_cm' => $reading->water_level_cm,
            'device_state' => $reading->device_state,
            'switches_wet' => $reading->switchesWet(),
            'level_label' => $reading->levelLabel(),
            'temperature_c' => $reading->temperature_c,
            'humidity_percent' => $reading->humidity_percent,
            'rain' => $reading->rain,
            'wind_direction' => $reading->wind_direction,
            'wind_speed' => $reading->wind_speed,
            'status' => $reading->status->value,
            'status_label' => $reading->status->label(),
            'recorded_at' => $reading->recorded_at->toIso8601ZuluString(),
            'is_demo' => $reading->is_demo,
        ];
    }

    public function road(RoadSegment $road): array
    {
        $result = $this->roads->evaluate($road);

        return [
            'id' => $road->id,
            'name' => $road->name,
            'description' => $road->description,
            'geometry' => $road->geometry,
            'sensor_id' => $road->sensor_id,
            'is_demo' => $road->is_demo,
            'status' => $result->status->value,
            'status_label' => $result->status->label(),
            'reason' => $result->reason,
            'evidence_at' => $result->asOf?->toIso8601ZuluString(),
        ];
    }

    public function alert(Alert $alert): array
    {
        return [
            'id' => $alert->id,
            'level' => $alert->level->value,
            'level_label' => $alert->level->label(),
            'source' => $alert->source,
            'title' => $alert->title,
            'message' => $alert->message,
            'sensor_id' => $alert->sensor_id,
            'is_demo' => $alert->is_demo,
            'is_active' => $alert->resolved_at === null,
            'started_at' => $alert->started_at->toIso8601ZuluString(),
            'resolved_at' => $alert->resolved_at?->toIso8601ZuluString(),
        ];
    }

    public function report(RoadReport $report): array
    {
        return [
            'id' => $report->id,
            'condition' => $report->condition->value,
            'note' => $report->note,
            'reported_by' => $report->user?->name,
            ...($report->relationLoaded('road') ? ['road' => $report->road->only('id', 'name', 'is_demo')] : []),
            'created_at' => $report->created_at->toIso8601ZuluString(),
        ];
    }

    /**
     * One plain sentence about live data. "No hazard" is never claimed while any sensor lacks a status.
     *
     * @param  array<string, int>  $live
     * @return array{headline: string, detail: string, state: string}
     */
    public function headline(array $live): array
    {
        [$headline, $detail, $state] = match (true) {
            $live['critical'] > 0 => ['Critical water level detected', 'Avoid affected roads and follow local authorities.', 'critical'],
            $live['alert'] + $live['affected_roads'] + $live['active_alerts'] > 0 => ['Take care: there are active warnings', 'Check the affected roads before you travel.', 'alert'],
            $live['sensors'] === 0 => ['No live sensors are connected yet', 'There are no real readings to show.', 'unknown'],
            $live['unknown'] + $live['unclassified'] > 0 => ['Some sensors have no current status', 'AgooWatch cannot confirm conditions everywhere right now.', 'unknown'],
            default => ['No hazard detected by live sensors', 'Conditions can change quickly, so check again before you travel.', 'normal'],
        };

        return compact('headline', 'detail', 'state');
    }

    /** Live and demo figures are always counted separately. */
    public function dashboard(): array
    {
        $sensors = Sensor::active()->with(['latestReading', 'threshold'])->orderBy('name')->get()->map($this->sensor(...));
        $roads = RoadSegment::withEvidence()->orderBy('name')->get()->map($this->road(...));
        $alerts = Alert::active()->latest('started_at')->limit(100)->get()->map($this->alert(...));

        $summary = function (bool $demo) use ($sensors, $roads, $alerts) {
            $own = $sensors->where('is_demo', $demo);

            return [
                'sensors' => $own->count(),
                ...collect(FloodStatus::cases())->mapWithKeys(fn ($s) => [$s->value => $own->where('status', $s->value)->count()]),
                'affected_roads' => $roads->where('is_demo', $demo)->whereIn('status', ['potentially_unsafe', 'impassable'])->count(),
                'active_alerts' => $alerts->where('is_demo', $demo)->count(),
            ];
        };

        return [
            'summary' => ['live' => $summary(false), 'demo' => $summary(true)],
            'sensors' => $sensors->all(),
            'roads' => $roads->all(),
            'active_alerts' => $alerts->all(),
        ];
    }
}
