<?php

namespace App\Http\Middleware;

use App\Models\Sensor;
use Closure;
use Illuminate\Http\Request;

class AuthenticateDevice
{
    public function handle(Request $request, Closure $next)
    {
        $key = (string) $request->header('X-Device-Key');
        $sensor = $key === '' ? null : Sensor::where('device_key_hash', hash('sha256', $key))->first();
        abort_if($sensor === null, 401, 'Invalid device key.');
        abort_unless($sensor->is_active, 403, 'This sensor is deactivated.');
        $request->attributes->set('sensor', $sensor);

        return $next($request);
    }
}
