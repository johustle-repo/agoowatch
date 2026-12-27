<x-layout :title="$road['name']">
<div class="grid gap-5 lg:grid-cols-2">
    <div class="space-y-5">
        <section class="card space-y-2">
            <p class="flex flex-wrap items-center gap-2"><x-badge :status="$road['status']" :label="$road['status_label']" /> @if ($road['is_demo'])<x-demo /> <b>Simulated condition.</b>@endif</p>
            <p class="text-lg font-semibold text-navy">{{ $road['reason'] }}</p>
            <p class="text-sm text-slate-600">Based on data from <x-time :at="$road['evidence_at']" /></p>
            @if ($road['description'])<p>{{ $road['description'] }}</p>@endif
        </section>
        <section class="card">
            <h2 class="h2">Alternative routes</h2>
            <p>{{ $alternatives['message'] }}</p>
            <ul class="mt-2 space-y-3">
                @foreach ($alternatives['routes'] as $route)
                    <li class="rounded-xl bg-blue-50 p-4">
                        <p class="font-bold">{{ $route['name'] }} @if ($route['is_demo'])<x-demo />@endif</p>
                        <p class="mb-3 text-sm">About {{ number_format($route['distance_m'] / 1000, 1) }} km</p>
                        <ol class="relative mb-3 space-y-3 before:absolute before:top-2 before:bottom-2 before:left-[7px] before:w-0.5 before:bg-route">
                            @foreach (["Leave {$road['name']}", ...array_map(fn ($name) => "Take $name", $route['roads']), "Rejoin {$road['name']}"] as $step)
                                <li class="relative flex items-center gap-3"><span class="size-4 shrink-0 rounded-full border-4 {{ $loop->first || $loop->last ? 'border-navy bg-white' : 'border-route bg-route' }}"></span>{{ $step }}</li>
                            @endforeach
                        </ol>
                        <p class="text-sm text-slate-600">Route checked <x-time :at="$route['verified_at']" /></p>
                    </li>
                @endforeach
            </ul>
        </section>
        @can('operate')
            <section id="report" class="card scroll-mt-4">
                <h2 class="h2">Report road condition</h2>
                <form method="post" action="{{ route('roads.report', $road['id']) }}" class="space-y-4">
                    @csrf
                    <x-field name="condition" label="Condition" hint="Caution and impassable stay in force until someone submits a newer report.">
                        <select id="condition" name="condition" class="input" required>
                            <option value="">Choose…</option>
                            @foreach (['passable' => 'Passable', 'caution' => 'Caution', 'impassable' => 'Impassable'] as $value => $label)<option value="{{ $value }}" @selected(old('condition') === $value)>{{ $label }}</option>@endforeach
                        </select>
                    </x-field>
                    <x-field name="note" label="Note (optional)"><textarea id="note" name="note" rows="3" maxlength="500" class="input">{{ old('note') }}</textarea></x-field>
                    <button class="btn">Submit report</button>
                </form>
            </section>
        @endcan
    </div>
    <div class="space-y-5">
        <div data-map="road" data-source="road-data" data-center="{{ json_encode(config('agoowatch.map_center')) }}" class="isolate h-80 lg:h-[28rem] rounded-2xl shadow-sm" role="region" aria-label="Map of this road and its alternatives"></div>
        <p class="text-sm">@if ($alternatives['routes'])<b class="text-route">Solid blue line:</b> alternative route. White circles: where it leaves and rejoins this road. @endif{{ in_array($road['status'], ['potentially_unsafe', 'impassable']) ? 'Dashed line: affected road.' : 'Coloured line: this road.' }}</p>
        <script type="application/json" id="road-data">{!! json_encode(['road' => $road, 'routes' => $alternatives['routes']], JSON_HEX_TAG | JSON_HEX_AMP) !!}</script>
        @can('operate')
            <section class="card">
                <h2 class="h2">Staff reports</h2>
                @forelse ($reports as $report)
                    <div class="border-b border-slate-100 py-2">
                        <p><b class="capitalize">{{ $report['condition'] }}</b> by {{ $report['reported_by'] ?? 'a removed user' }}, <x-time :at="$report['created_at']" /></p>
                        @if ($report['note'])<p class="whitespace-pre-line">{{ $report['note'] }}</p>@endif
                    </div>
                @empty<p>No reports yet.</p>@endforelse
            </section>
        @endcan
        <section class="card">
            <h2 class="h2">Status history</h2>
            @forelse ($logs as $log)
                <p class="border-b border-slate-100 py-2"><b>{{ $log->status->label() }}</b>, <x-time :at="$log->created_at" /><br>{{ $log->reason }}</p>
            @empty<p>No status changes yet.</p>@endforelse
        </section>
    </div>
</div>
</x-layout>
