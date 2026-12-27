@php
    $levels = [
        'normal' => ['Normal', 'The water is below its alert limit. Conditions can still change quickly, so check again before you leave.'],
        'alert' => ['Alert', 'The water has reached its alert limit. Nearby roads are marked potentially unsafe. Look for a detour before you travel.'],
        'critical' => ['Critical', 'The water has reached its critical limit. Avoid affected roads and follow local authorities.'],
        'unknown' => ['Unknown', 'There is no recent reading. AgooWatch never treats missing data as safe, and neither should you.'],
    ];
@endphp
<x-layout title="Flood and road monitoring for Agoo" bare wide>
    <section class="bg-navy text-white">
        <div class="mx-auto grid max-w-7xl items-center gap-10 px-4 pt-10 pb-24 lg:grid-cols-[5fr_6fr] lg:pt-16 lg:pb-28">
            <div>
                <h1 class="text-4xl leading-[1.1] font-bold text-balance sm:text-5xl lg:text-6xl">Check the water before you take the road</h1>
                <p class="mt-5 max-w-xl text-lg text-slate-200">AgooWatch shows water levels from sensors in Agoo, La Union, marks roads that may be flooded, and suggests a detour when one has been checked.</p>
                <div class="mt-8 flex flex-wrap gap-3">
                    <a class="btn min-h-13 bg-sun px-6 text-lg text-navy hover:bg-amber-300" href="{{ route('dashboard') }}">Check conditions now</a>
                    <a class="btn min-h-13 border border-white/50 px-6 text-lg hover:bg-white/15" href="{{ route('map') }}"><x-icon name="map" />Open live map</a>
                </div>
                @if ($app)<p class="mt-5"><a href="#app" class="inline-flex min-h-11 items-center gap-2 font-semibold underline underline-offset-4"><x-icon name="device" />Get the Android app</a></p>@endif
            </div>
            <div data-levels class="overflow-hidden rounded-3xl bg-white text-slate-900">
                @foreach ($levels as $key => [$label, $text])
                    <div data-level="{{ $key }}" @if (! $loop->first) hidden @endif>
                        <x-scene :status="$key" class="block h-52 w-full sm:h-72" />
                        <p class="min-h-28 px-5 pt-4 sm:min-h-22"><b class="text-navy">Example: {{ $label }}.</b> {{ $text }}</p>
                    </div>
                @endforeach
                <div role="group" aria-label="See what each flood level means" class="grid grid-cols-2 gap-2 px-5 pb-5 sm:grid-cols-4">
                    @foreach ($levels as $key => [$label])
                        <button type="button" data-show="{{ $key }}" aria-pressed="{{ $loop->first ? 'true' : 'false' }}" class="btn-light aria-pressed:border-navy aria-pressed:bg-navy aria-pressed:text-white">{{ $label }}</button>
                    @endforeach
                </div>
            </div>
        </div>
    </section>

    <div class="mx-auto max-w-7xl px-4">
        <section id="live" aria-label="Conditions now" class="card relative -mt-14 flex flex-wrap items-center gap-x-5 gap-y-3 shadow-lg">
            <span class="disc size-14 {{ ['normal' => 'bg-green-700 text-white', 'alert' => 'bg-amber-200 text-amber-950', 'critical' => 'bg-red-700 text-white'][$now['state']] ?? 'bg-slate-200 text-slate-700' }}"><x-icon :name="['normal' => 'check', 'alert' => 'warning', 'critical' => 'cross'][$now['state']] ?? 'question'" width="28" height="28" /></span>
            <div class="min-w-60 grow basis-0">
                <h2 class="text-xl font-bold text-navy">Right now: {{ $now['headline'] }}</h2>
                <p>{{ $now['detail'] }}</p>
                <p class="mt-1 text-sm text-slate-600">Last updated <x-time :at="now()" /></p>
                @if ($hasDemo)<p class="mt-1 text-sm"><x-demo /> The dashboard and map currently show simulated readings.</p>@endif
            </div>
            <a class="btn" href="{{ route('dashboard') }}">See details</a>
        </section>

        <section class="py-16 lg:py-20">
            <h2 class="max-w-2xl text-3xl font-bold text-navy">From the river to your route</h2>
            <ol class="mt-8 grid gap-8 md:grid-cols-3">
                @foreach ([
                    ['drop', 'Sensors watch the water', 'Devices beside rivers and roads send readings, each with its time and place.'],
                    ['bell', 'Limits trigger alerts', 'Each reading is checked against flood limits. Reaching one raises an alert and marks the roads nearby.'],
                    ['route', 'You see a way around', 'If a detour has been checked and shows no hazard, it appears on the map. If there is none, AgooWatch says so.'],
                ] as [$icon, $title, $text])
                    <li class="border-t-4 border-teal pt-5">
                        <x-icon :name="$icon" width="36" height="36" class="text-brand" />
                        <h3 class="mt-3 text-xl font-bold text-navy">{{ $title }}</h3>
                        <p class="mt-1 text-slate-700">{{ $text }}</p>
                    </li>
                @endforeach
            </ol>
        </section>

        <section id="app" class="mb-16 grid scroll-mt-4 items-center gap-x-10 overflow-hidden rounded-3xl bg-[#dcf1f5] md:grid-cols-2 lg:mb-20">
            <div class="p-6 sm:p-10 md:pr-0">
                <h2 class="text-3xl font-bold text-balance text-navy">AgooWatch on your phone</h2>
                <ul class="mt-6 space-y-4">
                    @foreach ([
                        ['clock', 'Keeps the last update on your phone, with its time, when the signal drops.'],
                        ['route', 'Shows affected roads and checked detours on the map.'],
                        ['road', 'Lets responders report a road from where they are standing.'],
                    ] as [$icon, $text])
                        <li class="flex gap-3"><x-icon :name="$icon" width="24" height="24" class="text-brand" />{{ $text }}</li>
                    @endforeach
                </ul>
                @if ($app)
                    <a class="btn mt-8 min-h-13 px-6 text-lg" href="{{ $app['url'] }}" @if ($app['is_file']) download="AgooWatch.apk" @endif><x-icon name="download" />{{ $app['label'] }}</a>
                    <p class="mt-3 text-sm text-slate-700">{{ $app['detail'] }}</p>
                @else
                    <p class="mt-8 rounded-xl bg-white p-4"><b class="text-navy">The Android app is not ready to download yet.</b> Until then, this website works in your phone's browser.</p>
                @endif
            </div>
            <figure class="px-6 pt-2 md:pt-10">
                <div class="flex h-72 items-start justify-center gap-4 overflow-hidden sm:h-96">
                    <img src="/images/app-welcome.webp" alt="The app's welcome page with buttons to check conditions or sign in" width="540" height="1200" loading="lazy" class="h-auto w-[8.5rem] rounded-t-3xl border-4 border-b-0 border-navy sm:w-52">
                    <img src="/images/app-map.webp" alt="The app's map with sensors, an affected road and a detour" width="540" height="1200" loading="lazy" class="mt-10 h-auto w-[8.5rem] rounded-t-3xl border-4 border-b-0 border-navy sm:w-52">
                </div>
                <figcaption class="bg-[#dcf1f5] py-3 text-center text-sm text-slate-700">The map shown uses demo data.</figcaption>
            </figure>
        </section>

        <section class="grid overflow-hidden rounded-3xl bg-white md:grid-cols-2">
            <div class="p-6 sm:p-10">
                <h2 class="text-2xl font-bold text-navy">When the water is rising</h2>
                <ul class="mt-5 space-y-4">
                    @foreach (['Do not walk or drive through flood water. Its depth and current are hard to judge.', 'Follow evacuation and road instructions from local authorities.', 'Check AgooWatch again just before you leave, and look at the time of the reading.'] as $tip)
                        <li class="flex gap-3"><x-icon name="check" class="mt-0.5 text-brand" />{{ $tip }}</li>
                    @endforeach
                </ul>
            </div>
            <div class="flex flex-col justify-center gap-3 bg-red-800 p-6 text-white sm:p-10">
                <h2 class="text-2xl font-bold">In danger now?</h2>
                <p>AgooWatch cannot send help. Call the national emergency hotline.</p>
                <a href="tel:911" class="btn min-h-13 w-fit bg-white px-6 text-xl text-red-800 hover:bg-red-50"><x-icon name="phone" />Call 911</a>
            </div>
        </section>

        <section class="flex flex-wrap items-center justify-between gap-4 py-12">
            <div><h2 class="text-xl font-bold text-navy">Responders and staff</h2><p class="text-slate-700">Sign in to report road conditions. Everyone else can use AgooWatch without an account.</p></div>
            @auth<a class="btn-light" href="{{ route('dashboard') }}">Go to dashboard</a>@else<a class="btn-light" href="{{ route('login') }}"><x-icon name="user" />Staff sign in</a>@endauth
        </section>
    </div>
</x-layout>
