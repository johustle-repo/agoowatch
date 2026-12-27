@php
    $live = $summary['live']; $demo = $summary['demo'];
    $count = fn (int $real, int $fake) => $real.' live'.($fake ? ", $fake demo" : '');
    $links = ['sensors_without_status' => 'admin.sensors.index', 'sensors_inactive' => 'admin.sensors.index', 'routes_unverified' => 'admin.roads.index'];
@endphp
<x-layout title="Overview">
    <x-slot:actions>
        <a class="btn" href="{{ route('admin.alerts.index') }}"><x-icon name="bell" />Publish an alert</a>
    </x-slot:actions>
    <div id="live-admin" data-live class="grid items-start gap-6 lg:grid-cols-3">
        <div class="space-y-6 lg:col-span-2">
            <section class="card">
                <h2 class="h2">Needs your attention</h2>
                @if (! $tasks)<p>Nothing is waiting for an administrator.</p>@endif
                <ul class="divide-y divide-slate-200">
                    @foreach ($tasks as $task)
                        <li class="flex flex-wrap items-center gap-4 py-4 first:pt-0 last:pb-0">
                            <span class="disc bg-amber-200 text-lg font-bold text-amber-950">{{ $task['count'] }}</span>
                            <div class="min-w-48 grow basis-0"><h3 class="font-bold text-navy">{{ $task['title'] }}</h3><p class="text-slate-700">{{ $task['detail'] }}</p></div>
                            <a class="btn-light" href="{{ route($links[$task['key']]) }}" aria-label="Review: {{ $task['title'] }}">Review</a>
                        </li>
                    @endforeach
                </ul>
            </section>
            <section class="card">
                <h2 class="h2">Latest road reports</h2>
                @if (! $recent_reports)<p>No one has reported a road yet.</p>@endif
                <ul>@foreach ($recent_reports as $report)<x-report-item :$report by />@endforeach</ul>
            </section>
        </div>
        <section class="card">
            <h2 class="h2">Manage</h2>
            <ul class="-mx-3 -mb-3">
                @foreach ([
                    ['admin.sensors.index', 'drop', 'Sensors and thresholds', $count($live['sensors'], $demo['sensors']).' active'],
                    ['admin.roads.index', 'route', 'Roads and routes', $count($roads['live'], $roads['demo'])],
                    ['admin.alerts.index', 'bell', 'Alerts', $count($live['active_alerts'], $demo['active_alerts']).' active'],
                    ['admin.users.index', 'user', 'Users', $users.' active '.Str::plural('account', $users)],
                ] as [$route, $icon, $label, $detail])
                    <li><a href="{{ route($route) }}" class="flex min-h-16 items-center gap-3 rounded-xl px-3 hover:bg-mist"><x-icon :name="$icon" width="26" height="26" class="text-brand" /><span><b class="block text-navy">{{ $label }}</b><span class="text-sm text-slate-600">{{ $detail }}</span></span></a></li>
                @endforeach
            </ul>
        </section>
    </div>
</x-layout>
