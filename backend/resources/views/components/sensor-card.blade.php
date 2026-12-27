@props(['sensor'])
@php $r = $sensor['latest_reading']; @endphp
<li class="card flex gap-4">
    <x-gauge :$sensor />
    <div class="min-w-0 grow">
        <p><a class="link" href="{{ route('sensors.show', $sensor['id']) }}">{{ $sensor['name'] }}</a> @if ($sensor['is_demo'])<x-demo />@endif</p>
        <p class="mt-1 mb-1.5 text-2xl font-bold text-navy">{{ $r['level_label'] ?? 'No readings yet' }}</p>
        <x-badge :status="$sensor['status']" :label="$sensor['status_label']" />
        @if ($r)<p class="mt-2 text-sm text-slate-600"><x-time :at="$r['recorded_at']" />@if ($sensor['is_stale'])<br><b>Out of date</b>@endif</p>@endif
    </div>
</li>
