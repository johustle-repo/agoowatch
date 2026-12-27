<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\Alert;
use App\Services\Presenter;
use Illuminate\Http\Request;

class AlertController extends Controller
{
    public function index()
    {
        return view('admin.alerts', ['alerts' => Alert::active()->latest('started_at')->get()]);
    }

    public function store(Request $request, Presenter $present)
    {
        $data = $request->validate([
            'level' => ['required', 'in:alert,critical'],
            'title' => ['required', 'string', 'max:160'],
            'message' => ['required', 'string', 'max:1000'],
        ]);
        $alert = Alert::create([...$data, 'source' => Alert::SOURCE_MANUAL, 'started_at' => now(), 'created_by' => $request->user()->id]);

        return $request->expectsJson()
            ? response()->json(['data' => $present->alert($alert->refresh())], 201)
            : back()->with('ok', 'Alert published.');
    }

    public function resolve(Request $request, Alert $alert, Presenter $present)
    {
        // Sensor alerts follow the readings; closing one by hand would hide a live hazard.
        abort_unless($alert->source === Alert::SOURCE_MANUAL, 422, 'Sensor alerts close when the water level returns to Normal.');
        if ($alert->resolved_at === null) {
            $alert->update(['resolved_at' => now()]);
        }

        return $request->expectsJson()
            ? ['data' => $present->alert($alert)]
            : back()->with('ok', 'Alert resolved.');
    }
}
