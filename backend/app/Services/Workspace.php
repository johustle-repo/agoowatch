<?php

namespace App\Services;

use App\Models\AlternativeRoute;
use App\Models\RoadReport;
use App\Models\Sensor;
use App\Models\User;
use Illuminate\Support\Collection;

/** What responders and administrators see first after signing in. Shared by the web pages and the API. */
class Workspace
{
    public function __construct(private Presenter $present) {}

    /** Newest road reports, from one person or from everyone. */
    public function reports(?User $user = null, int $limit = 20): Collection
    {
        return RoadReport::with(['road', 'user'])
            ->when($user, fn ($q) => $q->whereBelongsTo($user))
            ->latest('id')->limit($limit)->get()->map($this->present->report(...));
    }

    /** Affected roads first, then roads nobody can vouch for. */
    public function roadsToCheck(): Collection
    {
        $order = ['impassable' => 0, 'potentially_unsafe' => 1, 'unknown' => 2];

        return collect($this->present->dashboard()['roads'])
            ->filter(fn ($road) => isset($order[$road['status']]))
            ->sortBy(fn ($road) => $order[$road['status']])->values();
    }

    public function overview(): array
    {
        $data = $this->present->dashboard();
        $silent = collect($data['sensors'])->where('is_demo', false)->whereIn('status', ['unknown', 'unclassified'])->count();
        $inactive = Sensor::where('is_active', false)->count();
        $unverified = AlternativeRoute::whereNull('verified_at')->count();

        return [
            'summary' => $data['summary'],
            'roads' => collect($data['roads'])->countBy(fn ($road) => $road['is_demo'] ? 'demo' : 'live')->union(['live' => 0, 'demo' => 0])->all(),
            'users' => User::where('is_active', true)->count(),
            'tasks' => collect([
                ['sensors_without_status', $silent, 'Live sensors without a current status', 'Check that each device is on and has flood thresholds.'],
                ['sensors_inactive', $inactive, 'Deactivated sensors', 'Hidden from the public. Confirm the location, then activate them.'],
                ['routes_unverified', $unverified, 'Detours waiting for verification', 'Not shown to the public until someone checks them.'],
            ])->filter(fn ($task) => $task[1] > 0)
                ->map(fn ($task) => array_combine(['key', 'count', 'title', 'detail'], $task))->values()->all(),
            'recent_reports' => $this->reports(limit: 10)->all(),
        ];
    }
}
