<?php

namespace Tests\Feature;

use App\Enums\Role;
use App\Models\RoadSegment;
use App\Models\Sensor;
use App\Services\FloodStatusService;
use Database\Seeders\DemoSeeder;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

class RoadSafetyTest extends TestCase
{
    private function level(Sensor $sensor, float $level, int $minutesAgo = 0): void
    {
        app(FloodStatusService::class)->record($sensor, $level, now()->subMinutes($minutesAgo));
    }

    private function assertRoad(RoadSegment $road, string $status): void
    {
        $this->getJson("/api/v1/roads/{$road->id}")->assertOk()->assertJsonPath('data.status', $status);
    }

    private function report(RoadSegment $road, string $condition): void
    {
        $this->actingAs($this->user(Role::Staff), 'sanctum')->postJson("/api/v1/roads/{$road->id}/reports", ['condition' => $condition])->assertCreated();
    }

    public function test_admin_can_make_a_line_follow_streets(): void
    {
        $points = ['points' => [[16.30, 120.30], [16.31, 120.31]]];
        $this->actingAs($this->user(Role::Staff))->postJson('/admin/roads/follow-streets', $points)->assertForbidden();
        $this->actingAs($this->user(Role::Admin));
        Http::fake(['*' => Http::sequence()
            ->push(['code' => 'Ok', 'waypoints' => [['distance' => 4.2], ['distance' => 80.4]], 'routes' => [['distance' => 900.4, 'geometry' => ['coordinates' => [[120.3, 16.3], [120.3, 16.3], [120.305, 16.302], [120.31, 16.31]]]]]])
            ->push(['code' => 'NoRoute'])]);
        $this->postJson('/admin/roads/follow-streets', $points)->assertOk()
            ->assertExactJson(['data' => ['geometry' => [[16.3, 120.3], [16.302, 120.305], [16.31, 120.31]], 'distance_m' => 900, 'furthest_move_m' => 80]]);
        Http::assertSent(fn ($r) => str_contains($r->url(), '120.3,16.3;120.31,16.31'));
        $this->postJson('/admin/roads/follow-streets', $points)->assertServiceUnavailable()->assertJsonStructure(['message']);
        $this->postJson('/admin/roads/follow-streets', ['points' => [[16.3, 120.3]]])->assertUnprocessable();
    }

    public function test_demo_detour_is_continuous_and_reseeding_is_safe(): void
    {
        $this->seed(DemoSeeder::class);
        $this->travel(1)->minutes();
        $this->seed(DemoSeeder::class);
        $this->assertDatabaseCount('road_segments', 4);
        $this->assertDatabaseCount('alternative_routes', 1);
        $road = RoadSegment::where('name', 'Demo road 1')->sole();
        $data = $this->getJson("/api/v1/roads/{$road->id}")->assertJsonPath('data.alternatives.state', 'available')->json('data');
        $line = $data['alternatives']['routes'][0]['geometry'];
        $this->assertSame([$data['geometry'][0], end($data['geometry'])], [$line[0], end($line)]);
        for ($i = 1; $i < count($line); $i++) {
            // About 330 m: a longer straight jump would mean the line leaves the streets.
            $this->assertLessThan(0.003, hypot($line[$i][0] - $line[$i - 1][0], $line[$i][1] - $line[$i - 1][1]));
        }
    }

    public function test_road_follows_its_configured_threshold(): void
    {
        $sensor = $this->sensor();
        $early = $this->road('Early', $sensor);
        $late = $this->road('Late', $sensor, unsafeAt: 'critical');
        $this->assertRoad($early, 'unknown');

        $this->level($sensor, 60, 2);
        $this->assertRoad($early, 'potentially_unsafe');
        $this->assertRoad($late, 'clear');

        $this->level($sensor, 100, 1);
        $this->assertRoad($late, 'potentially_unsafe');
        $this->assertSame(['clear', 'potentially_unsafe'], $late->statusLogs()->orderBy('id')->get()->map(fn ($l) => $l->status->value)->all());
    }

    public function test_old_normal_becomes_unknown_but_old_hazard_stays(): void
    {
        $sensor = $this->sensor();
        $road = $this->road('Road', $sensor);
        $this->level($sensor, 10);
        $this->assertRoad($road, 'clear');
        $this->travel(2)->hours();
        $this->assertRoad($road, 'unknown');
        $this->level($sensor, 80);
        $this->travel(2)->days();
        $this->assertRoad($road, 'potentially_unsafe');
    }

    public function test_most_cautious_evidence_wins(): void
    {
        $sensor = $this->sensor();
        $road = $this->road('Road', $sensor);
        $this->level($sensor, 10);
        $this->report($road, 'impassable');
        $this->assertRoad($road, 'impassable');
        $this->travel(3)->days();
        $this->level($sensor, 10);
        $this->assertRoad($road, 'impassable');
        $this->report($road, 'passable');
        $this->assertRoad($road, 'clear');
        $this->level($sensor, 90, -1);
        $this->assertRoad($road, 'potentially_unsafe');
    }

    public function test_alternative_needs_verification_connection_and_current_evidence(): void
    {
        [$flooded, $dry] = [$this->sensor('WET'), $this->sensor('DRY')];
        $a = [16.30, 120.30];
        $b = [16.30, 120.31];
        $c = [16.31, 120.305];
        $main = $this->road('Main', $flooded, [$a, $b]);
        $one = $this->road('One', $dry, [$a, $c]);
        $two = $this->road('Two', $dry, [$b, $c]); // drawn backwards on purpose
        $far = $this->road('Far', $dry, [[16.4, 120.4], [16.41, 120.4]]);
        $admin = $this->user(Role::Admin);
        $state = fn () => $this->getJson("/api/v1/roads/{$main->id}")->json('data.alternatives');

        $this->assertSame('unknown', $state()['state']);
        $this->level($dry, 5, 1);
        $this->level($flooded, 5, 2);
        $this->assertSame('not_needed', $state()['state']);
        $this->level($flooded, 120, 1);

        $url = "/admin/roads/{$main->id}/alternatives";
        $this->actingAs($admin)->post($url, ['name' => 'Bad', 'segments' => [$far->id]])->assertSessionHasErrors('segments');
        $this->actingAs($admin)->post($url, ['name' => 'Half', 'segments' => [$one->id]])->assertSessionHasErrors('segments');
        $this->actingAs($admin)->post($url, ['name' => 'Detour', 'segments' => [$one->id, $two->id, '']])->assertSessionHasNoErrors();
        $this->assertSame('none_verified', $state()['state']);

        $route = $main->alternatives()->first();
        $this->actingAs($admin)->post("/admin/alternatives/{$route->id}/verify")->assertSessionHasErrors('confirm');
        $this->actingAs($admin)->post("/admin/alternatives/{$route->id}/verify", ['confirm' => 1])->assertSessionHasNoErrors();
        $result = $state();
        $this->assertSame('available', $result['state']);
        $this->assertEquals([$a, $c, $b], $result['routes'][0]['geometry']);
        $this->assertGreaterThan(2000, $result['routes'][0]['distance_m']);

        $this->report($two, 'caution');
        $this->assertSame('none_verified', $state()['state']);
        $this->report($two, 'passable');
        $this->assertSame('available', $state()['state']);
        $this->travel(2)->hours(); // road One now has only an out-of-date reading
        $this->assertSame('none_verified', $state()['state']);

        $this->level($dry, 5);
        $this->assertSame('available', $state()['state']);
        $this->actingAs($admin)->put("/admin/roads/{$one->id}", ['name' => 'One', 'unsafe_at' => 'alert', 'sensor_id' => $dry->id, 'geometry' => "16.30, 120.30\n16.305, 120.301\n16.31, 120.305"])->assertSessionHasNoErrors();
        $this->assertNull($route->fresh()->verified_at);
        $this->assertSame('none_verified', $state()['state']);
    }
}
