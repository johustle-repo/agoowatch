<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\Alert;
use App\Models\Sensor;
use App\Models\Threshold;
use App\Services\FirebaseImporter;
use App\Services\FloodStatusService;
use App\Services\Presenter;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;
use RuntimeException;

class SensorController extends Controller
{
    public function index(Presenter $present)
    {
        return view('admin.sensors.index', [
            'sensors' => Sensor::with(['latestReading', 'threshold'])->orderBy('name')->get()
                ->map(fn ($s) => [...$present->sensor($s), 'is_active' => $s->is_active, 'last_seen_at' => $s->last_seen_at]),
            'default' => Threshold::whereNull('sensor_id')->first(),
        ]);
    }

    public function create()
    {
        return view('admin.sensors.form', ['sensor' => new Sensor]);
    }

    public function edit(Sensor $sensor)
    {
        return view('admin.sensors.form', compact('sensor'));
    }

    public function store(Request $request, FloodStatusService $flood)
    {
        $sensor = new Sensor;
        $this->save($request, $sensor, $flood);

        return redirect()->route('admin.sensors.edit', $sensor)->with('ok', 'Sensor added.')->with('device_key', $sensor->issueDeviceKey());
    }

    public function update(Request $request, Sensor $sensor, FloodStatusService $flood)
    {
        $this->save($request, $sensor, $flood);

        return redirect()->route('admin.sensors.index')->with('ok', 'Sensor saved.');
    }

    public function key(Sensor $sensor)
    {
        return redirect()->route('admin.sensors.edit', $sensor)->with('ok', 'New device key created. The old key no longer works.')->with('device_key', $sensor->issueDeviceKey());
    }

    public function import(Sensor $sensor, FirebaseImporter $importer)
    {
        try {
            $r = $importer->import($sensor);
        } catch (RuntimeException $e) {
            return back()->withErrors(['firebase_device' => $e->getMessage()]);
        }

        return back()->with('ok', $r['read'] === 0 ? 'Firebase has no new readings for this device.' : "{$r['read']} new Firebase entries read, {$r['saved']} saved.");
    }

    public function defaultThreshold(Request $request)
    {
        $data = $request->validate($this->levels(true));
        Threshold::whereNull('sensor_id')->firstOrNew()->fill($data)->save();
        foreach (Sensor::active()->doesntHave('threshold')->get() as $sensor) {
            app(FloodStatusService::class)->refresh($sensor);
        }

        return back()->with('ok', 'Default thresholds saved.');
    }

    private function save(Request $request, Sensor $sensor, FloodStatusService $flood): void
    {
        $data = $request->validate([
            'code' => ['required', 'string', 'max:50', 'regex:/^[A-Za-z0-9_-]+$/', Rule::unique('sensors')->ignore($sensor)],
            'name' => ['required', 'string', 'max:120'],
            'description' => ['nullable', 'string', 'max:500'],
            'latitude' => ['required', 'numeric', 'between:-90,90'],
            'longitude' => ['required', 'numeric', 'between:-180,180'],
            'firebase_device' => [Rule::prohibitedIf($sensor->is_demo), 'nullable', 'string', 'max:100', 'regex:/^[A-Za-z0-9_-]+$/', Rule::unique('sensors')->ignore($sensor)],
            ...$this->levels(false),
        ]);
        $sensor->fill([...$data, 'is_active' => $request->boolean('is_active')])->save();

        if (isset($data['alert_level_cm'])) {
            Threshold::updateOrCreate(['sensor_id' => $sensor->id], ['alert_level_cm' => $data['alert_level_cm'], 'critical_level_cm' => $data['critical_level_cm']]);
        } else {
            $sensor->threshold()->delete();
        }
        $flood->refresh($sensor);
        if (! $sensor->is_active) {
            Alert::active()->where('sensor_id', $sensor->id)->where('source', Alert::SOURCE_SENSOR)->update(['resolved_at' => now()]);
        }
    }

    private function levels(bool $required): array
    {
        $presence = fn (string $other) => $required ? ['required'] : ['nullable', "required_with:$other"];

        return [
            'alert_level_cm' => [...$presence('critical_level_cm'), 'numeric', 'gt:0', 'max:'.config('agoowatch.max_water_level_cm')],
            'critical_level_cm' => [...$presence('alert_level_cm'), 'numeric', 'gt:alert_level_cm', 'max:'.config('agoowatch.max_water_level_cm')],
        ];
    }
}
