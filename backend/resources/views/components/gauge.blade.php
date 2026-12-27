@props(['sensor'])
{{-- A water post: a measured level against its two limits, or the four flood switches of a switch device. --}}
@php
    $r = $sensor['latest_reading'];
    $t = $sensor['threshold'];
    $cm = $r['water_level_cm'] ?? null;
    $wet = $r['switches_wet'] ?? null;
    $max = $t ? $t['critical_level_cm'] * 1.3 : null;
    $at = fn ($value) => round(min(100, $value / $max * 100), 1);
    $fill = match ($sensor['status']) { 'normal' => 'bg-teal', 'alert' => 'bg-amber-500', 'critical' => 'bg-red-700', default => 'bg-slate-400' };
    $text = match (true) {
        $r === null => 'No readings yet',
        $cm !== null && $t !== null => "Water level $cm cm. Alert from {$t['alert_level_cm']} cm, Critical from {$t['critical_level_cm']} cm.",
        $wet !== null => "$wet of 4 flood switches are wet.",
        default => $r['level_label'],
    };
@endphp
<div role="img" aria-label="{{ $text }}" {{ $attributes->class('relative h-32 w-16 shrink-0') }}>
    @if ($sensor['uses_flood_switches'])
        <div class="flex h-full w-9 flex-col-reverse gap-1 rounded-lg border-2 border-navy bg-white p-1">
            @foreach (['bg-teal', 'bg-amber-500', 'bg-red-700', 'bg-red-700'] as $i => $colour)
                <span class="grow rounded-sm {{ $wet !== null && $i < $wet ? ($sensor['is_stale'] ? 'bg-slate-400' : $colour) : 'bg-slate-200' }}"></span>
            @endforeach
        </div>
    @else
        <div class="relative h-full w-9 overflow-hidden rounded-lg border-2 border-navy bg-slate-100">
            @if ($cm !== null && $t)
                <div class="absolute inset-x-0 bottom-0 {{ $fill }}" style="height: {{ $at($cm) }}%"><div class="h-1 bg-white/45"></div></div>
            @endif
        </div>
        @if ($t)
            @foreach (['alert_level_cm' => 'text-amber-800', 'critical_level_cm' => 'text-red-800'] as $key => $colour)
                <span class="absolute left-7 flex translate-y-1/2 items-center gap-1 text-xs font-bold {{ $colour }}" style="bottom: {{ $at($t[$key]) }}%"><span class="h-0.5 w-3 bg-current"></span>{{ $t[$key] }}</span>
            @endforeach
        @endif
    @endif
</div>
