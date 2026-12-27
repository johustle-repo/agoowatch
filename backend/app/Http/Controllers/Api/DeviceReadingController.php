<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Services\FloodStatusService;
use App\Services\Presenter;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Illuminate\Validation\ValidationException;

class DeviceReadingController extends Controller
{
    public function store(Request $request, FloodStatusService $flood, Presenter $present)
    {
        $data = $request->validate([
            'water_level_cm' => ['required', 'numeric', 'between:0,'.config('agoowatch.max_water_level_cm')],
            // An explicit offset is required so local and UTC times cannot be confused.
            'recorded_at' => ['required', 'string', 'date_format:Y-m-d\TH:i:sP,Y-m-d\TH:i:sp'],
        ]);
        $recordedAt = Carbon::parse($data['recorded_at']);
        if ($recordedAt->gt(now()->addMinutes(5)) || $recordedAt->lt(now()->subDays(7))) {
            throw ValidationException::withMessages(['recorded_at' => 'The time must be within the last 7 days and not in the future.']);
        }

        [$reading, $created] = $flood->record($request->attributes->get('sensor'), round((float) $data['water_level_cm'], 2), $recordedAt);

        return response()->json(['data' => $present->reading($reading), 'meta' => ['duplicate' => ! $created]], $created ? 201 : 200);
    }
}
