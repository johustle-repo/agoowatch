<?php

namespace Tests\Feature;

use App\Enums\FloodStatus;
use App\Enums\Role;
use App\Models\Alert;
use App\Models\Sensor;
use App\Services\FirebaseImporter;
use Illuminate\Http\Client\Factory;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

class FirebaseImportTest extends TestCase
{
    private array $history = [];

    protected function setUp(): void
    {
        parent::setUp();
        config(['agoowatch.firebase' => ['url' => 'https://example.test/', 'secret' => 'top-secret', 'keep_seconds' => 60]]);
        // Behaves like Firebase: starts at a key, inclusive, and does not promise any order.
        Http::fake(function ($request) {
            $from = json_decode($request['startAt'] ?? '""');
            $page = array_filter($this->history, fn ($key) => strcmp($key, $from) >= 0, ARRAY_FILTER_USE_KEY);
            ksort($page, SORT_STRING);

            return Http::response(array_reverse(array_slice($page, 0, (int) $request['limitToFirst'])) ?: null);
        });
    }

    private function linked(): Sensor
    {
        $sensor = $this->sensor(threshold: false);
        $sensor->update(['firebase_device' => 'node-1']);

        return $sensor;
    }

    private function push(string $flood, int $secondsAgo, array $extra = []): void
    {
        $this->history[sprintf('-K%05d', count($this->history))] = [
            'flood' => $flood, 'timestamp' => now('Asia/Manila')->subSeconds($secondsAgo)->format('Y-m-d H:i:s'),
            'ts' => now()->addHours(8)->timestamp, 'temperature' => 30.9, 'humidity' => 62, 'rain' => 'LIGHT RAIN', 'wind_direction' => 'NorthWest', 'wind_speed' => 0.1173, ...$extra,
        ];
    }

    private function import(Sensor $sensor): array
    {
        return app(FirebaseImporter::class)->import($sensor->fresh());
    }

    public function test_it_saves_new_readings_once_with_the_right_time_and_no_invented_level(): void
    {
        $this->freezeSecond();
        $sensor = $this->linked();
        $this->push('NO FLOOD', 120);
        $this->push('NO FLOOD', 0, ['humidity' => 900, 'temperature' => 'x']);

        $this->assertSame(['read' => 2, 'saved' => 2, 'invalid' => 0], $this->import($sensor));
        $this->assertSame(['read' => 0, 'saved' => 0, 'invalid' => 0], $this->import($sensor));

        [$first, $second] = $sensor->readings()->oldest('recorded_at')->get();
        $this->assertTrue($first->recorded_at->equalTo(now()->subSeconds(120)));
        $this->assertNull($first->water_level_cm);
        $this->assertSame([30.9, 62.0, 0.12, 'LIGHT RAIN'], [$first->temperature_c, $first->humidity_percent, $first->wind_speed, $first->rain]);
        $this->assertNull($second->humidity_percent);
        $this->assertNull($second->temperature_c);
        $this->getJson('/api/v1/sensors')->assertJsonPath('data.0.status', 'normal')->assertJsonPath('data.0.threshold', null)
            ->assertJsonPath('data.0.latest_reading.water_level_cm', null)->assertJsonPath('data.0.latest_reading.level_label', 'No flood');
        foreach (['/dashboard', "/sensors/{$sensor->id}"] as $page) {
            $this->get($page)->assertOk()->assertSee('No flood');
        }
    }

    public function test_frequent_readings_are_thinned_but_every_change_is_kept(): void
    {
        $sensor = $this->linked();
        for ($i = 24; $i >= 0; $i--) {
            $this->push($i === 13 ? 'WARNING' : 'NORMAL', $i * 5 + 1);
        }
        $this->assertSame(25, $this->import($sensor)['read']);
        $this->assertSame(['NORMAL', 'WARNING', 'NORMAL', 'NORMAL'], $sensor->readings()->oldest('recorded_at')->pluck('device_state')->all());
    }

    public function test_device_states_drive_alerts_and_a_fault_never_clears_a_hazard(): void
    {
        $sensor = $this->linked();
        $road = $this->road('R', $sensor);
        $steps = [['NORMAL', 'normal', 0], ['WARNING', 'alert', 1], ['CRITICAL', 'critical', 1], ['DANGER', 'critical', 1],
            ['INVALID FLOOD SEQUENCE', 'critical', 1], ['NO FLOOD', 'normal', 0], ['INVALID FLOOD SEQUENCE', 'unknown', 0], ['SOMETHING NEW', 'unknown', 0]];
        foreach ($steps as $i => [$state, $status, $alerts]) {
            $this->push($state, 60 - $i);
            $this->import($sensor);
            $this->getJson('/api/v1/sensors')->assertJsonPath('data.0.status', $status);
            $this->assertSame($alerts, Alert::active()->count(), $state);
            $road = $this->getJson('/api/v1/roads')->json('data.0.status');
            $this->assertSame(['normal' => 'clear', 'unknown' => 'unknown'][$status] ?? 'potentially_unsafe', $road);
        }
        $this->assertStringContainsString('reported', Alert::first()->message);
    }

    public function test_old_data_is_not_called_normal_and_bad_entries_are_skipped(): void
    {
        $sensor = $this->linked();
        $this->push('NO FLOOD', 86400 * 90);
        $this->push('NO FLOOD', -3600);
        $this->push('NO FLOOD', 0, ['timestamp' => '2026-13-45 10:00:00']);
        $this->push('NO FLOOD', 0, ['timestamp' => null]);
        $this->history['-K99999'] = 'text';
        $this->assertSame(['read' => 5, 'saved' => 1, 'invalid' => 4], $this->import($sensor));
        $this->assertSame('-K99999', $sensor->fresh()->firebase_cursor);
        $this->getJson('/api/v1/sensors')->assertJsonPath('data.0.status', 'unknown');
    }

    public function test_long_backlogs_continue_on_the_next_page(): void
    {
        $sensor = $this->linked();
        for ($i = 2100; $i > 0; $i--) {
            $this->push('NO FLOOD', $i * 5);
        }
        $this->assertSame(2100, $this->import($sensor)['read']);
        $this->assertSame(175, $sensor->readings()->count());
    }

    public function test_failures_are_reported_without_the_secret_and_lose_nothing(): void
    {
        $sensor = $this->linked();
        Http::swap(new Factory);
        Http::fake(['*' => Http::response(['error' => 'Permission denied'], 401)]);
        $this->artisan('agoowatch:firebase-import')->expectsOutputToContain('HTTP 401')->doesntExpectOutputToContain('top-secret')->assertFailed();
        $this->assertNull($sensor->fresh()->firebase_cursor);
        Http::assertSent(fn ($r) => str_contains($r->url(), '/devices/node-1/history.json') && $r['auth'] === 'top-secret');
    }

    public function test_only_administrators_link_and_fetch_and_demo_sensors_cannot_be_linked(): void
    {
        $sensor = $this->sensor();
        $demo = $this->sensor('D', demo: true);
        $form = fn (Sensor $s, string $device) => ['code' => $s->code, 'name' => $s->name, 'latitude' => 16.3, 'longitude' => 120.3, 'is_active' => 1, 'firebase_device' => $device];
        $this->push('WARNING', 5);

        $this->actingAs($this->user(Role::Staff))->post("/admin/sensors/{$sensor->id}/import")->assertForbidden();
        $this->actingAs($this->user(Role::Admin));
        $this->put("/admin/sensors/{$demo->id}", $form($demo, 'node-1'))->assertSessionHasErrors('firebase_device');
        $this->put("/admin/sensors/{$sensor->id}", $form($sensor, '../users'))->assertSessionHasErrors('firebase_device');
        $this->put("/admin/sensors/{$sensor->id}", $form($sensor, 'node-1'))->assertSessionHasNoErrors();
        $this->get("/admin/sensors/{$sensor->id}/edit")->assertOk()->assertSee('Fetch now');
        $this->post("/admin/sensors/{$sensor->id}/import")->assertSessionHas('ok');
        $this->assertSame(FloodStatus::Alert, $sensor->readings()->sole()->status);

        // Another device means another history, so reading starts from the beginning.
        $this->put("/admin/sensors/{$sensor->id}", $form($sensor, 'node-2'))->assertSessionHasNoErrors();
        $this->assertNull($sensor->fresh()->firebase_cursor);
    }
}
