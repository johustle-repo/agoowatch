<?php

namespace Database\Seeders;

use App\Models\RoadSegment;
use App\Models\Sensor;
use App\Models\Threshold;
use App\Services\FloodStatusService;
use Illuminate\Database\Seeder;
use RuntimeException;

/** Fictional data for trying the system. Nothing here is a real sensor, road or measurement. */
class DemoSeeder extends Seeder
{
    public function run(FloodStatusService $flood): void
    {
        if (app()->isProduction()) {
            throw new RuntimeException('Demo data must not be added to production.');
        }
        // Real street shapes from OpenStreetMap (ODbL), so lines look right on the map.
        // The sensors, levels and road conditions are all made up.
        $lines = json_decode(file_get_contents(__DIR__.'/demo_roads.json'), true, flags: JSON_THROW_ON_ERROR);

        $sensors = [];
        // code => [road the sensor sits on, simulated levels from oldest to newest]
        foreach ([
            'DEMO-A' => ['Demo road 1', [20, 35, 60, 95, 130]],
            'DEMO-B' => ['Demo road 2', [15, 18, 20, 19, 18]],
            'DEMO-C' => ['Demo road 4', [30, 42, 55, 58, 61]],
        ] as $code => [$on, $levels]) {
            [$lat, $lng] = $lines[$on][intdiv(count($lines[$on]), 2)];
            $sensor = Sensor::firstOrNew(['code' => $code]);
            $sensor->fill(['name' => "Demo sensor {$code[5]}", 'latitude' => $lat, 'longitude' => $lng, 'description' => 'Fictional sensor for demonstration only.']);
            $sensor->forceFill(['is_demo' => true])->save();
            Threshold::firstOrCreate(['sensor_id' => $sensor->id], ['alert_level_cm' => 50, 'critical_level_cm' => 100]);
            $sensors[$code] = [$sensor, $levels];
        }

        $roads = [];
        foreach (['Demo road 1' => 'DEMO-A', 'Demo road 2' => 'DEMO-B', 'Demo road 3' => 'DEMO-B', 'Demo road 4' => 'DEMO-C'] as $name => $code) {
            $road = RoadSegment::where('is_demo', true)->where('name', $name)->first() ?? new RoadSegment(['name' => $name]);
            $road->fill(['description' => 'Simulated condition for demonstration only. The line follows a real street, but this is not a real road status.', 'sensor_id' => $sensors[$code][0]->id, 'geometry' => $lines[$name]]);
            $road->forceFill(['is_demo' => true])->save();
            $roads[$name] = $road;
        }

        $route = $roads['Demo road 1']->alternatives()->firstOrCreate(['name' => 'Demo detour via roads 2 and 3']);
        $route->segments()->sync([$roads['Demo road 2']->id => ['position' => 0], $roads['Demo road 3']->id => ['position' => 1]]);
        $route->forceFill(['verified_at' => now()])->save();

        foreach ($sensors as [$sensor, $levels]) {
            foreach ($levels as $i => $level) {
                $flood->record($sensor, $level, now()->subMinutes((count($levels) - 1 - $i) * 10));
            }
            $flood->refresh($sensor);
        }
    }
}
