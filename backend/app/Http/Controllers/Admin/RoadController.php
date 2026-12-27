<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\AlternativeRoute;
use App\Models\RoadSegment;
use App\Models\Sensor;
use App\Services\AlternativeRouteService;
use App\Services\Presenter;
use App\Services\RoadStatusService;
use App\Services\StreetRouter;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\Rule;
use Illuminate\Validation\ValidationException;
use RuntimeException;

class RoadController extends Controller
{
    public function index(Presenter $present)
    {
        return view('admin.roads.index', ['roads' => RoadSegment::withEvidence()->orderBy('name')->get()->map($present->road(...))]);
    }

    public function create()
    {
        return $this->form(new RoadSegment);
    }

    public function edit(RoadSegment $road)
    {
        return $this->form($road);
    }

    public function store(Request $request, RoadStatusService $status)
    {
        return $this->save($request, new RoadSegment, $status);
    }

    public function update(Request $request, RoadSegment $road, RoadStatusService $status)
    {
        return $this->save($request, $road, $status);
    }

    public function destroy(RoadSegment $road)
    {
        if (DB::table('alternative_route_segments')->where('road_segment_id', $road->id)->exists()) {
            return back()->withErrors(['road' => 'This road is part of an alternative route. Remove that route first.']);
        }
        $road->delete();

        return redirect()->route('admin.roads.index')->with('ok', 'Road deleted.');
    }

    public function followStreets(Request $request, StreetRouter $router)
    {
        $data = $request->validate([
            'points' => ['required', 'array', 'between:2,25'],
            'points.*' => ['required', 'array', 'size:2'],
            'points.*.0' => ['required', 'numeric', 'between:-90,90'],
            'points.*.1' => ['required', 'numeric', 'between:-180,180'],
        ], ['points.between' => 'Mark between 2 and 25 points along the road first.']);
        try {
            return ['data' => $router->follow(array_map(fn ($p) => [(float) $p[0], (float) $p[1]], array_values($data['points'])))];
        } catch (RuntimeException $e) {
            return response()->json(['message' => $e->getMessage()], 503);
        }
    }

    public function addAlternative(Request $request, RoadSegment $road, AlternativeRouteService $service)
    {
        $data = $request->validate([
            'name' => ['required', 'string', 'max:120'],
            'segments' => ['required', 'array', 'between:1,10'],
            'segments.*' => ['nullable', 'integer', Rule::exists('road_segments', 'id')->where('is_demo', $road->is_demo), Rule::notIn([$road->id])],
        ]);
        $ids = array_values(array_filter($data['segments']));
        if ($ids === [] || count($ids) !== count(array_unique($ids))) {
            throw ValidationException::withMessages(['segments' => 'Choose at least one road, and use each road once.']);
        }
        $segments = RoadSegment::findMany($ids)->sortBy(fn ($s) => array_search($s->id, $ids))->values()->all();
        if ($service->connectedPath($road, $segments) === null) {
            throw ValidationException::withMessages(['segments' => 'These roads do not connect both ends of the affected road in this order.']);
        }
        DB::transaction(function () use ($road, $data, $ids) {
            $route = $road->alternatives()->create(['name' => $data['name']]);
            $route->segments()->attach(collect($ids)->mapWithKeys(fn ($id, $i) => [$id => ['position' => $i]])->all());
        });

        return back()->with('ok', 'Alternative route added. It is not shown to the public until you verify it.');
    }

    public function verifyAlternative(Request $request, AlternativeRoute $route)
    {
        if ($route->verified_at) {
            $route->clearVerification();

            return back()->with('ok', 'Verification removed.');
        }
        $request->validate(['confirm' => ['accepted']], ['confirm.accepted' => 'Confirm that you checked this route.']);
        $route->forceFill(['verified_at' => now(), 'verified_by' => $request->user()->id])->save();

        return back()->with('ok', 'Route verified.');
    }

    public function deleteAlternative(AlternativeRoute $route)
    {
        $route->delete();

        return back()->with('ok', 'Alternative route deleted.');
    }

    private function form(RoadSegment $road)
    {
        return view('admin.roads.form', [
            'road' => $road,
            'sensors' => Sensor::where('is_demo', $road->is_demo)->orderBy('name')->get(),
            'others' => RoadSegment::where('is_demo', $road->is_demo)->whereKeyNot($road->id)->orderBy('name')->get(),
            'alternatives' => $road->exists ? $road->alternatives()->with('segments')->get() : collect(),
        ]);
    }

    private function save(Request $request, RoadSegment $road, RoadStatusService $status)
    {
        $data = $request->validate([
            'name' => ['required', 'string', 'max:120'],
            'description' => ['nullable', 'string', 'max:500'],
            // Demo sensors must never drive the status of a real road.
            'sensor_id' => ['nullable', 'integer', Rule::exists('sensors', 'id')->where('is_demo', $road->is_demo)],
            'unsafe_at' => ['required', 'in:alert,critical'],
            'geometry' => ['required', 'string', 'max:30000'],
        ]);
        $data['geometry'] = $this->parseGeometry($data['geometry']);
        $moved = $road->exists && $road->geometry != $data['geometry'];
        $road->fill([...$data, 'sensor_id' => $data['sensor_id'] ?? null])->save();

        if ($moved) {
            // A route checked against the old line has to be checked again.
            AlternativeRoute::where('road_segment_id', $road->id)
                ->orWhereHas('segments', fn ($q) => $q->where('road_segments.id', $road->id))
                ->get()->each->clearVerification();
        }
        $status->sync($road);

        return redirect()->route('admin.roads.edit', $road)->with('ok', $moved ? 'Road saved. Routes using it must be verified again.' : 'Road saved.');
    }

    /** One "latitude, longitude" pair per line. */
    private function parseGeometry(string $text): array
    {
        $points = [];
        foreach (preg_split('/\R/', trim($text)) as $i => $line) {
            if (! preg_match('/^\s*(-?\d{1,2}(?:\.\d+)?)\s*,\s*(-?\d{1,3}(?:\.\d+)?)\s*$/', $line, $m) || abs($m[1]) > 90 || abs($m[2]) > 180) {
                throw ValidationException::withMessages(['geometry' => 'Line '.($i + 1).' is not a valid "latitude, longitude" pair.']);
            }
            $points[] = [round((float) $m[1], 7), round((float) $m[2], 7)];
        }
        if (count($points) < 2 || count($points) > 500) {
            throw ValidationException::withMessages(['geometry' => 'A road needs between 2 and 500 points.']);
        }

        return $points;
    }
}
