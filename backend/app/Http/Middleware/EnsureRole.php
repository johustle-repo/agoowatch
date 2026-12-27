<?php

namespace App\Http\Middleware;

use App\Enums\Role;
use Closure;
use Illuminate\Http\Request;

class EnsureRole
{
    public function handle(Request $request, Closure $next, string ...$roles)
    {
        abort_unless($request->user()?->hasRole(...array_map(Role::from(...), $roles)), 403, 'You do not have permission to do this.');

        return $next($request);
    }
}
