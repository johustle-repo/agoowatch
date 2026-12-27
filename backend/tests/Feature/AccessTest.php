<?php

namespace Tests\Feature;

use App\Enums\Role;
use App\Models\Alert;
use App\Models\Sensor;
use App\Models\User;
use App\Services\FloodStatusService;
use Database\Seeders\DatabaseSeeder;
use Database\Seeders\DemoSeeder;
use RuntimeException;
use Tests\TestCase;

class AccessTest extends TestCase
{
    public function test_public_pages_and_api_work_with_and_without_data(): void
    {
        $this->get('/')->assertOk()->assertSee('No live sensors are connected yet')->assertDontSee('DEMO DATA');
        $this->get('/dashboard')->assertOk()->assertSee('No live sensors are connected yet')->assertDontSee('These are not real conditions');
        $this->seed(DemoSeeder::class);
        $this->get('/')->assertOk()->assertSee('DEMO DATA');
        $this->get('/dashboard')->assertOk()->assertSee('DEMO DATA')->assertSee('These are not real conditions');
        $sensor = Sensor::first();
        foreach (['/map', '/alerts', '/alerts?status=active', '/alerts?status=resolved', "/sensors/{$sensor->id}", '/roads/1', '/login'] as $url) {
            $this->get($url)->assertOk();
        }
        $this->get('/roads/1')->assertSee('Demo detour via roads 2 and 3');
        foreach (['dashboard', 'sensors', 'roads', 'alerts', "sensors/{$sensor->id}/readings?per_page=2"] as $path) {
            $this->getJson("/api/v1/$path")->assertOk()->assertJsonStructure(['data', 'meta' => ['server_time']]);
        }
        $this->assertStringNotContainsString('device_key', $this->getJson('/api/v1/sensors')->content());
        $this->get('/nothing-here')->assertNotFound()->assertSee('Page not found');
        $this->getJson('/api/v1/roads/999')->assertNotFound()->assertJsonStructure(['message']);
    }

    public function test_app_download_appears_only_when_there_is_one(): void
    {
        config(['agoowatch.app' => ['store_url' => null, 'file' => 'missing.apk']]);
        $this->get('/')->assertOk()->assertSee('not ready to download yet')->assertDontSee('Download for Android');
        $this->get('/login')->assertOk()->assertDontSee('Get the Android app');

        // Any existing public file stands in for the app.
        config(['agoowatch.app.file' => 'robots.txt']);
        $this->get('/')->assertSee('Download for Android')->assertSee('robots.txt?v=')->assertDontSee('not ready to download yet');
        $this->get('/login')->assertSee('Get the Android app');

        config(['agoowatch.app.store_url' => 'https://play.google.com/store/apps/details?id=test']);
        $this->get('/')->assertSee('Get it on Google Play')->assertDontSee('robots.txt');
    }

    public function test_roles_limit_web_and_api_actions(): void
    {
        $road = $this->road('Road', $this->sensor());
        $url = "/api/v1/roads/{$road->id}/reports";
        $this->postJson($url, ['condition' => 'passable'])->assertUnauthorized();
        $this->actingAs($this->user(Role::Public), 'sanctum')->postJson($url, ['condition' => 'passable'])->assertForbidden();
        $this->actingAs($this->user(Role::Staff), 'sanctum')->postJson($url, ['condition' => 'flooded'])->assertUnprocessable();
        $this->actingAs($this->user(Role::Staff, false), 'sanctum')->postJson($url, ['condition' => 'passable'])->assertForbidden();

        $pages = ['/admin/sensors', '/admin/sensors/create', '/admin/sensors/1/edit', '/admin/roads', '/admin/roads/create', "/admin/roads/{$road->id}/edit", '/admin/alerts', '/admin/users', '/admin/users/create'];
        $pages[2] = '/admin/sensors/'.Sensor::first()->id.'/edit';
        foreach ($pages as $page) {
            $this->app['auth']->forgetGuards();
            $this->get($page)->assertRedirect('/login');
            $this->actingAs($this->user(Role::Staff), 'web')->get($page)->assertForbidden();
            $this->actingAs($this->user(Role::Admin), 'web')->get($page)->assertOk();
        }
    }

    public function test_api_login_logout_and_deactivation(): void
    {
        $user = $this->user(Role::Staff);
        $login = ['email' => $user->email, 'password' => 'password', 'device_name' => 'test'];
        $this->postJson('/api/v1/auth/login', [...$login, 'password' => 'wrong'])->assertUnprocessable();
        $token = $this->postJson('/api/v1/auth/login', $login)->assertOk()->assertJsonPath('data.user.role', 'staff')->json('data.token');
        $this->withToken($token)->getJson('/api/v1/auth/me')->assertOk();
        $this->withToken($token)->postJson('/api/v1/auth/logout')->assertNoContent();
        $this->app['auth']->forgetGuards();
        $this->withToken($token)->getJson('/api/v1/auth/me')->assertUnauthorized();

        $user->forceFill(['is_active' => false])->save();
        $this->postJson('/api/v1/auth/login', $login)->assertUnprocessable();
        for ($i = 0; $i < 5; $i++) {
            $last = $this->postJson('/api/v1/auth/login', $login);
        }
        $last->assertTooManyRequests();
    }

    public function test_web_login(): void
    {
        $user = $this->user(Role::Admin);
        $this->post('/login', ['email' => $user->email, 'password' => 'wrong'])->assertSessionHasErrors('email');
        $this->post('/login', ['email' => $user->email, 'password' => 'password'])->assertRedirect('/admin');
        $this->assertAuthenticated();
        $user->forceFill(['is_active' => false])->save();
        $this->app['auth']->forgetGuards();
        $this->get('/admin/users')->assertRedirect('/login');
    }

    public function test_each_role_lands_on_its_own_page(): void
    {
        $road = $this->road('Flooded road', $sensor = $this->sensor());
        $this->road('Quiet road', $this->sensor('S2'));
        app(FloodStatusService::class)->record($sensor, 200, now());
        $homes = ['public' => '/dashboard', 'staff' => '/staff', 'admin' => '/admin'];
        foreach ($homes as $role => $home) {
            $user = $this->user(Role::from($role));
            $this->post('/login', ['email' => $user->email, 'password' => 'password'])->assertRedirect($home);
            $this->get($home)->assertOk()->assertSee($user->role->label());
            $this->get('/staff')->assertStatus($role === 'public' ? 403 : 200);
            $this->get('/admin')->assertStatus($role === 'admin' ? 200 : 403);
            $this->post('/logout');
            $this->app['auth']->forgetGuards();
        }

        $staff = $this->user(Role::Staff);
        $road->reports()->create(['user_id' => $this->user(Role::Staff)->id, 'condition' => 'caution', 'note' => 'From a colleague']);
        $road->reports()->create(['user_id' => $staff->id, 'condition' => 'impassable', 'note' => 'From me']);
        $this->actingAs($staff)->get('/staff')->assertSeeInOrder(['Flooded road', 'Quiet road'])->assertSee('From me')->assertDontSee('From a colleague');
        $this->actingAs($this->user(Role::Admin))->get('/admin')->assertSee('From me')->assertSee('From a colleague')->assertSee('Live sensors without a current status');
    }

    public function test_workspace_api_follows_the_role(): void
    {
        $road = $this->road('Road', $this->sensor());
        $alert = ['level' => 'alert', 'title' => 'Test', 'message' => 'Test'];
        $this->getJson('/api/v1/my/reports')->assertUnauthorized();
        $this->postJson('/api/v1/alerts', $alert)->assertUnauthorized();
        $this->actingAs($this->user(Role::Public), 'sanctum')->getJson('/api/v1/my/reports')->assertForbidden();

        $this->actingAs($this->user(Role::Staff), 'sanctum');
        $this->postJson("/api/v1/roads/{$road->id}/reports", ['condition' => 'caution'])->assertCreated();
        $this->getJson('/api/v1/my/reports')->assertOk()->assertJsonCount(1, 'data')->assertJsonPath('data.0.road.name', 'Road');
        $this->getJson('/api/v1/admin/overview')->assertForbidden();
        $this->postJson('/api/v1/alerts', $alert)->assertForbidden();

        $this->actingAs($this->user(Role::Admin), 'sanctum');
        $this->getJson('/api/v1/my/reports')->assertJsonCount(0, 'data');
        $this->getJson('/api/v1/admin/overview')->assertOk()->assertJsonCount(1, 'data.recent_reports')->assertJsonPath('data.tasks.0.key', 'sensors_without_status');
        $this->postJson('/api/v1/alerts', [...$alert, 'level' => 'normal'])->assertUnprocessable();
        $id = $this->postJson('/api/v1/alerts', $alert)->assertCreated()->assertJsonPath('data.is_active', true)->assertJsonPath('data.is_demo', false)->json('data.id');
        $this->postJson("/api/v1/alerts/$id/resolve")->assertOk()->assertJsonPath('data.is_active', false);
        app(FloodStatusService::class)->record($road->sensor, 200, now());
        $this->postJson('/api/v1/alerts/'.Alert::active()->sole()->id.'/resolve')->assertUnprocessable();
    }

    public function test_admin_manages_sensors_thresholds_and_keys(): void
    {
        $this->actingAs($this->user(Role::Admin));
        $data = ['code' => 'NEW-1', 'name' => 'New', 'latitude' => 16.3, 'longitude' => 120.3, 'is_active' => 1];
        $this->post('/admin/sensors', [...$data, 'alert_level_cm' => 100, 'critical_level_cm' => 50])->assertSessionHasErrors('critical_level_cm');
        $this->post('/admin/sensors', [...$data, 'alert_level_cm' => 100])->assertSessionHasErrors('critical_level_cm');
        $this->post('/admin/sensors', [...$data, 'latitude' => 120.3])->assertSessionHasErrors('latitude');
        $key = $this->post('/admin/sensors', $data)->assertSessionHasNoErrors()->getSession()->get('device_key');
        $sensor = Sensor::first();
        $this->send($key, 60)->assertCreated()->assertJsonPath('data.status', 'unclassified');

        // Saving the defaults reclassifies the current level straight away.
        $this->put('/admin/thresholds/default', ['alert_level_cm' => 50, 'critical_level_cm' => 90])->assertSessionHasNoErrors();
        $this->assertSame('alert', Alert::active()->sole()->level->value);
        $this->put("/admin/sensors/{$sensor->id}", [...$data, 'alert_level_cm' => 70, 'critical_level_cm' => 90])->assertSessionHasNoErrors();
        $this->assertSame(0, Alert::active()->count());

        $this->post("/admin/sensors/{$sensor->id}/key")->assertSessionHas('device_key');
        $this->send($key, 5)->assertUnauthorized();
    }

    public function test_real_roads_cannot_use_demo_sensors(): void
    {
        $demo = $this->sensor('DEMO', demo: true);
        $this->actingAs($this->user(Role::Admin))
            ->post('/admin/roads', ['name' => 'Real', 'unsafe_at' => 'alert', 'sensor_id' => $demo->id, 'geometry' => "16.3,120.3\n16.31,120.3"])
            ->assertSessionHasErrors('sensor_id');
        $this->post('/admin/roads', ['name' => 'Real', 'unsafe_at' => 'alert', 'geometry' => "120.3,16.3\n16.31,120.3"])->assertSessionHasErrors('geometry');
        $this->post('/admin/roads', ['name' => 'Real', 'unsafe_at' => 'alert', 'geometry' => "16.3,120.3\n16.31,120.3"])->assertSessionHasNoErrors();
    }

    public function test_admin_alerts_and_users(): void
    {
        $admin = $this->user(Role::Admin);
        $this->actingAs($admin)->post('/admin/alerts', ['level' => 'alert', 'title' => '<b>x</b>', 'message' => 'Test'])->assertSessionHasNoErrors();
        $this->get('/alerts')->assertSee('&lt;b&gt;x&lt;/b&gt;', false);
        $this->post('/admin/alerts/'.Alert::first()->id.'/resolve')->assertRedirect();
        $this->assertSame(0, Alert::active()->count());
        app(FloodStatusService::class)->record($this->sensor(), 200, now());
        $this->post('/admin/alerts/'.Alert::active()->first()->id.'/resolve')->assertUnprocessable();

        $new = ['name' => 'R', 'email' => 'r@example.com', 'role' => 'staff', 'is_active' => 1, 'password' => 'short', 'password_confirmation' => 'short'];
        $this->post('/admin/users', $new)->assertSessionHasErrors('password');
        $this->post('/admin/users', [...$new, 'password' => 'longenough123', 'password_confirmation' => 'longenough123'])->assertSessionHasNoErrors();
        $created = User::where('email', 'r@example.com')->sole();
        $created->createToken('phone');
        $this->put("/admin/users/{$created->id}", ['name' => 'R', 'email' => 'r@example.com', 'role' => 'public', 'is_active' => 1])->assertSessionHasNoErrors();
        $this->assertSame(0, $created->tokens()->count());
        $this->put("/admin/users/{$admin->id}", ['name' => 'A', 'email' => $admin->email, 'role' => 'staff', 'is_active' => 1])->assertSessionHasErrors('role');
    }

    public function test_seeders_and_demo_command_are_safe(): void
    {
        config(['agoowatch.admin' => ['name' => 'A', 'email' => null, 'password' => null]]);
        $this->seed(DatabaseSeeder::class);
        $this->assertDatabaseCount('users', 0);
        config(['agoowatch.admin' => ['name' => 'A', 'email' => 'a@example.com', 'password' => 'a-long-password']]);
        $this->seed(DatabaseSeeder::class);
        $this->assertTrue(User::sole()->hasRole(Role::Admin));

        $this->sensor('REAL');
        $this->artisan('agoowatch:demo-reading', ['code' => 'REAL', 'level' => 5])->assertFailed();
        $this->artisan('agoowatch:refresh')->assertSuccessful();

        $this->app['env'] = 'production';
        $this->expectException(RuntimeException::class);
        (new DemoSeeder)->run(app(FloodStatusService::class));
    }
}
