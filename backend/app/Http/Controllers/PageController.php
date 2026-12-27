<?php

namespace App\Http\Controllers;

use App\Models\Alert;
use App\Models\RoadSegment;
use App\Models\Sensor;
use App\Services\AlternativeRouteService;
use App\Services\MobileApp;
use App\Services\Presenter;
use Illuminate\Http\Request;

class PageController extends Controller
{
    public function __construct(private Presenter $present) {}

    public function home(MobileApp $app)
    {
        $summary = $this->present->dashboard()['summary'];

        return view('landing', [
            'now' => $this->present->headline($summary['live']),
            'app' => $app->download(),
            'hasDemo' => $summary['demo']['sensors'] > 0,
        ]);
    }

    public function dashboard()
    {
        $data = $this->present->dashboard();

        return view('dashboard', [...$data, 'now' => $this->present->headline($data['summary']['live'])]);
    }

    public function map()
    {
        return view('map');
    }

    public function alerts(Request $request)
    {
        $filter = in_array($request->query('status'), ['active', 'resolved'], true) ? $request->query('status') : null;
        $alerts = Alert::query()
            ->when($filter === 'active', fn ($q) => $q->active())
            ->when($filter === 'resolved', fn ($q) => $q->whereNotNull('resolved_at'))
            ->latest('started_at')->latest('id')->paginate(20)->withQueryString()->through($this->present->alert(...));

        return view('alerts', compact('alerts', 'filter'));
    }

    public function sensor(Sensor $sensor)
    {
        abort_unless($sensor->is_active, 404);

        return view('sensor', [
            'sensor' => $this->present->sensor($sensor),
            'readings' => $sensor->readings()->latest('recorded_at')->paginate(25)->through($this->present->reading(...)),
        ]);
    }

    public function road(Request $request, int $road, AlternativeRouteService $alternatives)
    {
        $road = RoadSegment::withEvidence()->findOrFail($road);
        $staff = $request->user()?->can('operate');

        return view('road', [
            'road' => $this->present->road($road),
            'alternatives' => $alternatives->recommend($road),
            'reports' => $staff ? $road->reports()->with('user')->latest('id')->limit(20)->get()->map($this->present->report(...)) : [],
            'logs' => $road->statusLogs()->latest('id')->limit(10)->get(),
        ]);
    }
}
