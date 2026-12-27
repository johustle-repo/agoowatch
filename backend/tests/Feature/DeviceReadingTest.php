<?php

namespace Tests\Feature;

use App\Models\Alert;
use Tests\TestCase;

class DeviceReadingTest extends TestCase
{
    public function test_only_a_valid_active_device_key_is_accepted(): void
    {
        $sensor = $this->sensor();
        $old = $sensor->issueDeviceKey();
        $key = $sensor->issueDeviceKey();

        $this->send('', 10)->assertUnauthorized();
        $this->send($old, 10)->assertUnauthorized();
        $this->send($key, 10)->assertCreated()->assertJsonPath('data.status', 'normal');
        $this->assertStringNotContainsString($key, $sensor->fresh()->device_key_hash);

        $sensor->update(['is_active' => false]);
        $this->send($key, 10)->assertForbidden();
    }

    public function test_invalid_readings_are_rejected(): void
    {
        $key = $this->sensor()->issueDeviceKey();
        foreach ([-1, 2001, 'abc', null, [5]] as $level) {
            $this->send($key, $level)->assertUnprocessable()->assertJsonValidationErrors('water_level_cm');
        }
        foreach (['yesterday', now()->format('Y-m-d H:i:s'), now()->addHour()->toIso8601ZuluString(), now()->subDays(8)->toIso8601ZuluString(), 1700000000] as $time) {
            $this->send($key, 5, $time)->assertUnprocessable()->assertJsonValidationErrors('recorded_at');
        }
        $this->assertDatabaseCount('sensor_readings', 0);
    }

    public function test_offset_times_are_stored_as_utc_and_retries_are_safe(): void
    {
        $key = $this->sensor()->issueDeviceKey();
        $time = now()->subMinute()->startOfSecond();
        $this->send($key, 12.5, $time->copy()->tz('Asia/Manila')->toIso8601String())->assertCreated()
            ->assertJsonPath('data.recorded_at', $time->toIso8601ZuluString());
        $this->send($key, 12.5, $time->toIso8601ZuluString())->assertOk()->assertJsonPath('meta.duplicate', true);
        $this->assertDatabaseCount('sensor_readings', 1);
    }

    public function test_thresholds_include_their_exact_value_and_alerts_follow_the_level(): void
    {
        $key = $this->sensor()->issueDeviceKey();
        $steps = [[49.99, 'normal', 0], [50, 'alert', 1], [70, 'alert', 1], [100, 'critical', 1], [10, 'normal', 0]];
        foreach ($steps as $i => [$level, $status, $active]) {
            $this->send($key, $level, now()->subMinutes(10 - $i)->toIso8601ZuluString())->assertCreated()->assertJsonPath('data.status', $status);
            $this->assertSame($active, Alert::active()->count());
        }
        $this->assertSame(2, Alert::count());
    }

    public function test_a_late_old_reading_does_not_change_the_current_status(): void
    {
        $key = $this->sensor()->issueDeviceKey();
        $this->send($key, 120)->assertCreated();
        $this->send($key, 5, now()->subHour()->toIso8601ZuluString())->assertCreated();
        $this->assertSame(1, Alert::active()->count());
        $this->getJson('/api/v1/sensors')->assertJsonPath('data.0.status', 'critical');
    }

    public function test_without_a_threshold_a_reading_is_never_called_normal(): void
    {
        $key = $this->sensor(threshold: false)->issueDeviceKey();
        $this->send($key, 1)->assertCreated()->assertJsonPath('data.status', 'unclassified');
    }

    public function test_a_device_cannot_choose_its_demo_flag(): void
    {
        $key = $this->sensor(demo: true)->issueDeviceKey();
        $this->postJson('/api/v1/device/readings', ['water_level_cm' => 60, 'recorded_at' => now()->toIso8601ZuluString(), 'is_demo' => false], ['X-Device-Key' => $key])
            ->assertCreated()->assertJsonPath('data.is_demo', true);
        $this->assertTrue(Alert::first()->is_demo);
        $this->getJson('/api/v1/dashboard')->assertJsonPath('data.summary.live.sensors', 0)->assertJsonPath('data.summary.live.active_alerts', 0)
            ->assertJsonPath('data.summary.demo.alert', 1);
    }
}
