<?php

namespace App\Console\Commands;

use App\Models\Sensor;
use App\Services\FloodStatusService;
use Illuminate\Console\Command;

class DemoReading extends Command
{
    protected $signature = 'agoowatch:demo-reading {code : Code of a demo sensor} {level : Water level in cm}';

    protected $description = 'Add a simulated reading to a demo sensor';

    public function handle(FloodStatusService $flood): int
    {
        $sensor = Sensor::where('code', $this->argument('code'))->where('is_demo', true)->first();
        $level = $this->argument('level');
        if (! $sensor || ! is_numeric($level) || $level < 0 || $level > config('agoowatch.max_water_level_cm')) {
            $this->error('Give the code of a demo sensor and a valid water level. Real sensors are never simulated.');

            return self::FAILURE;
        }
        [$reading] = $flood->record($sensor, (float) $level, now());
        $this->info("DEMO reading saved: {$reading->water_level_cm} cm, {$reading->status->label()}.");

        return self::SUCCESS;
    }
}
