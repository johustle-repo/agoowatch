@php
    $demo = $summary['demo'];
    $affected = collect($roads)->whereIn('status', ['impassable', 'potentially_unsafe'])->sortBy('status');
@endphp
<x-layout title="Flood conditions" bare>
    <div id="live">
        <section class="grid overflow-hidden rounded-3xl bg-white shadow-sm md:grid-cols-2">
            <div class="order-last flex flex-col justify-center p-6 sm:p-10 md:order-none">
                <h1 class="text-3xl leading-tight font-bold text-balance text-navy lg:text-4xl">{{ $now['headline'] }}</h1>
                <p class="mt-3 text-lg text-slate-700">{{ $now['detail'] }}</p>
                <div class="mt-6 flex flex-wrap gap-3"><a class="btn" href="{{ route('map') }}"><x-icon name="map" />Open live map</a><a class="btn-light" href="#roads"><x-icon name="road" />Check roads</a></div>
                <p class="mt-6 flex items-center gap-2 text-sm text-slate-600"><x-icon name="clock" width="16" height="16" />Last updated <x-time :at="now()" /></p>
            </div>
            <x-scene :status="$now['state']" class="h-44 w-full sm:h-56 md:h-full md:min-h-80" />
        </section>
        @if ($demo['sensors'] + $demo['active_alerts'] > 0)
            <p class="mt-4 rounded-xl bg-purple-50 px-4 py-3 text-purple-950"><x-demo /> The readings below are simulated. These are not real conditions.</p>
        @endif
    </div>

    <div class="mt-6 grid gap-6 lg:grid-cols-3">
        <section class="lg:col-span-2" aria-label="Map">
            <div data-map="live" data-center="{{ json_encode(config('agoowatch.map_center')) }}" class="isolate h-80 rounded-2xl shadow-sm lg:h-full lg:min-h-[28rem]" role="region" aria-label="Map of sensors and roads"></div>
        </section>
        <section id="live-attention" data-live class="card">
            <h2 class="h2">Needs attention</h2>
            @forelse ($active_alerts as $alert)<x-alert-item :$alert />@empty
                @if ($affected->isEmpty())<p>No active alerts or affected roads in AgooWatch.</p>@endif
            @endforelse
            @if ($affected->isNotEmpty())
                <h3 class="mt-5 mb-1 font-bold text-navy">Affected roads</h3>
                <ul class="-mx-3">
                    @foreach ($affected as $road)
                        <li><a href="{{ route('roads.show', $road['id']) }}" class="flex min-h-11 items-center gap-3 rounded-xl px-3 hover:bg-mist"><x-icon name="route" class="text-route" /><span class="grow font-semibold">{{ $road['name'] }} @if ($road['is_demo'])<x-demo />@endif</span><span class="link text-sm">Details</span></a></li>
                    @endforeach
                </ul>
            @endif
            <p class="mt-4"><a class="link" href="{{ route('alerts') }}">Alert history</a></p>
        </section>
    </div>

    <div id="live-lists" data-live>
        <h2 class="h2 mt-10">Water levels</h2>
        @if ($sensors)
            <ul class="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">@foreach ($sensors as $sensor)<x-sensor-card :$sensor />@endforeach</ul>
        @else<p class="card">No sensors have been added.</p>@endif
        <h2 id="roads" class="h2 mt-10 scroll-mt-4">Roads</h2>
        <div class="card">
            @if ($roads)
                <ul class="-m-2 grid gap-x-4 lg:grid-cols-2">
                    @foreach (collect($roads)->sortBy(fn ($r) => ['impassable' => 0, 'potentially_unsafe' => 1, 'unknown' => 2][$r['status']] ?? 3) as $road)<x-road-row :$road />@endforeach
                </ul>
            @else<p>No roads have been added.</p>@endif
        </div>
    </div>
</x-layout>
