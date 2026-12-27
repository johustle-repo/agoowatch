<?php

namespace App\Http\Controllers;

use App\Enums\RoadCondition;
use App\Models\RoadSegment;
use App\Services\Presenter;
use App\Services\RoadStatusService;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

/** Staff road reports, used by both the web form and the mobile API. */
class RoadReportController extends Controller
{
    public function index(RoadSegment $road, Presenter $present)
    {
        return ['data' => $road->reports()->with('user')->latest('id')->limit(50)->get()->map($present->report(...))];
    }

    public function store(Request $request, RoadSegment $road, RoadStatusService $status, Presenter $present)
    {
        $data = $request->validate([
            'condition' => ['required', Rule::enum(RoadCondition::class)],
            'note' => ['nullable', 'string', 'max:500'],
        ]);
        $report = $road->reports()->create([...$data, 'user_id' => $request->user()->id]);
        $status->sync($road);

        return $request->expectsJson()
            ? response()->json(['data' => $present->report($report)], 201)
            : redirect()->route('roads.show', $road)->with('ok', 'Road condition reported.');
    }
}
