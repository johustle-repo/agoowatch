<?php

namespace Tests;

use App\Enums\Role;
use App\Models\RoadSegment;
use App\Models\Sensor;
use App\Models\Threshold;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Foundation\Testing\TestCase as BaseTestCase;

abstract class TestCase extends BaseTestCase
{
    use RefreshDatabase;

    protected function user(Role $role, bool $active = true): User
    {
        $user = User::factory()->create();
        $user->forceFill(['role' => $role, 'is_active' => $active])->save();

        return $user;
    }

    protected function sensor(string $code = 'S1', bool $demo = false, bool $threshold = true): Sensor
    {
        $sensor = new Sensor(['code' => $code, 'name' => "Sensor $code", 'latitude' => 16.3, 'longitude' => 120.3]);
        $sensor->forceFill(['is_demo' => $demo])->save();
        if ($threshold) {
            Threshold::create(['sensor_id' => $sensor->id, 'alert_level_cm' => 50, 'critical_level_cm' => 100]);
        }

        return $sensor;
    }

    protected function road(string $name, ?Sensor $sensor, array $geometry = [[16.3, 120.3], [16.3, 120.31]], string $unsafeAt = 'alert'): RoadSegment
    {
        $road = new RoadSegment(['name' => $name, 'sensor_id' => $sensor?->id, 'geometry' => $geometry, 'unsafe_at' => $unsafeAt]);
        $road->forceFill(['is_demo' => $sensor?->is_demo ?? false])->save();

        return $road;
    }

    protected function send(string $key, mixed $level, mixed $at = null)
    {
        return $this->postJson('/api/v1/device/readings', ['water_level_cm' => $level, 'recorded_at' => $at ?? now()->toIso8601ZuluString()], ['X-Device-Key' => $key]);
    }
}
