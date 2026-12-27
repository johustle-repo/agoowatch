<x-layout :title="$sensor['name']">
@php($weather = $readings->contains(fn ($r) => $r['temperature_c'] !== null || $r['rain'] !== null))
@php($latest = $sensor['latest_reading'])
<div id="live" class="space-y-6">
    <section class="card flex flex-col gap-6 sm:flex-row sm:items-center">
        <x-gauge :$sensor class="mx-auto sm:mx-4" />
        <div class="space-y-2">
            <p class="text-4xl font-bold text-navy">{{ $latest['level_label'] ?? 'No readings yet' }}</p>
            <p class="flex flex-wrap gap-2"><x-badge :status="$sensor['status']" :label="$sensor['status_label']" />@if ($sensor['is_demo'])<x-demo /> <b>Simulated, not a live reading.</b>@endif</p>
            @if ($sensor['is_stale'])<p class="font-semibold">There is no recent reading from this sensor.</p>@endif
            @if ($t = $sensor['threshold'])
                <p>Alert from {{ $t['alert_level_cm'] }} cm. Critical from {{ $t['critical_level_cm'] }} cm.</p>
            @elseif ($sensor['uses_flood_switches'])
                <p>This device reports flood states from switches at fixed heights, not a level in centimetres.</p>
            @else
                <p>No flood thresholds are configured, so readings are not classified.</p>
            @endif
            @if ($sensor['description'])<p>{{ $sensor['description'] }}</p>@endif
            <p class="text-sm text-slate-600">Code {{ $sensor['code'] }}. Location {{ $sensor['latitude'] }}, {{ $sensor['longitude'] }}.</p>
        </div>
    </section>
    <section class="card overflow-x-auto" tabindex="0" aria-label="Recent readings">
        <h2 class="h2">Readings</h2>
        <table class="table">
            <thead><tr><th scope="col">Recorded</th><th scope="col">Water level</th><th scope="col">Status when received</th>@if ($weather)<th scope="col">Weather</th>@endif</tr></thead>
            <tbody>
            @forelse ($readings as $r)
                <tr><td><x-time :at="$r['recorded_at']" /></td><td class="whitespace-nowrap"><b>{{ $r['level_label'] }}</b> @if ($r['is_demo'])<x-demo />@endif</td><td><x-badge :status="$r['status']" :label="$r['status_label']" /></td>@if ($weather)<td>{{ collect([$r['temperature_c'] !== null ? $r['temperature_c'].' °C' : null, $r['humidity_percent'] !== null ? $r['humidity_percent'].'% humidity' : null, $r['rain'] ? ucfirst(strtolower($r['rain'])) : null])->filter()->join(', ') }}</td>@endif</tr>
            @empty
                <tr><td colspan="{{ $weather ? 4 : 3 }}">No readings yet.</td></tr>
            @endforelse
            </tbody>
        </table>
    </section>
    {{ $readings->links() }}
</div>
</x-layout>
