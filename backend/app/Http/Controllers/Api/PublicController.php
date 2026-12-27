<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Alert;
use App\Models\RoadSegment;
use App\Models\Sensor;
use App\Services\AlternativeRouteService;
use App\Services\Presenter;
use Illuminate\Http\Request;

class PublicController extends Controller
{
    public function __construct(private Presenter $present) {}

    public function dashboard()
    {
        return $this->ok($this->present->dashboard());
    }

    public function sensors()
    {
        return $this->ok(Sensor::active()->with(['latestReading', 'threshold'])->orderBy('name')->get()->map($this->present->sensor(...)));
    }

    public function readings(Request $request, Sensor $sensor)
    {
        abort_unless($sensor->is_active, 404);
        $page = $sensor->readings()->latest('recorded_at')->paginate($this->perPage($request));

        return $this->page($page, $this->present->reading(...));
    }

    public function roads()
    {
        return $this->ok(RoadSegment::withEvidence()->orderBy('name')->get()->map($this->present->road(...)));
    }

    public function road(int $road, AlternativeRouteService $alternatives)
    {
        $road = RoadSegment::withEvidence()->findOrFail($road);

        return $this->ok([...$this->present->road($road), 'alternatives' => $alternatives->recommend($road)]);
    }

    public function alerts(Request $request)
    {
        $request->validate(['status' => ['nullable', 'in:active,resolved']]);
        $page = Alert::query()
            ->when($request->status === 'active', fn ($q) => $q->active())
            ->when($request->status === 'resolved', fn ($q) => $q->whereNotNull('resolved_at'))
            ->latest('started_at')->latest('id')->paginate($this->perPage($request));

        return $this->page($page, $this->present->alert(...));
    }

    private function perPage(Request $request): int
    {
        return (int) ($request->validate(['per_page' => ['nullable', 'integer', 'between:1,100']])['per_page'] ?? 25);
    }

    private function ok(mixed $data): array
    {
        return ['data' => $data, 'meta' => ['server_time' => now()->toIso8601ZuluString()]];
    }

    private function page($page, callable $map): array
    {
        return ['data' => collect($page->items())->map($map), 'meta' => [
            'server_time' => now()->toIso8601ZuluString(),
            'current_page' => $page->currentPage(), 'last_page' => $page->lastPage(), 'total' => $page->total(),
        ]];
    }
}
