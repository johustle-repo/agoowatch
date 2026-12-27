<?php

namespace App\Providers;

use App\Enums\Role;
use App\Models\User;
use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\Facades\URL;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    public function boot(): void
    {
        Model::preventLazyLoading($this->app->environment('testing'));
        if ($this->app->isProduction()) {
            URL::forceScheme('https');
        }

        Gate::define('operate', fn (User $user) => $user->is_active && $user->hasRole(Role::Staff, Role::Admin));
        Gate::define('administer', fn (User $user) => $user->is_active && $user->hasRole(Role::Admin));

        RateLimiter::for('api', fn (Request $r) => Limit::perMinute(120)->by($r->user()?->id ?: $r->ip()));
        RateLimiter::for('login', fn (Request $r) => [
            Limit::perMinute(5)->by(strtolower((string) $r->string('email')).'|'.$r->ip()),
            Limit::perMinute(30)->by($r->ip()),
        ]);
        RateLimiter::for('device', fn (Request $r) => Limit::perMinute(30)->by(hash('sha256', (string) $r->header('X-Device-Key')).'|'.$r->ip()));
    }
}
