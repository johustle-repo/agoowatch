@props(['status', 'label'])
@php
    [$classes, $icon] = match ($status) {
        'normal', 'clear' => ['bg-green-100 text-green-900', 'check'],
        'alert', 'potentially_unsafe' => ['bg-amber-200 text-amber-950', 'warning'],
        'critical', 'impassable' => ['bg-red-700 text-white', 'cross'],
        default => ['bg-slate-200 text-slate-800', 'question'],
    };
@endphp
<span class="inline-flex items-center gap-1 rounded-md px-2 py-0.5 text-sm font-semibold whitespace-nowrap {{ $classes }}"><x-icon :name="$icon" width="15" height="15" stroke-width="3" />{{ $label }}</span>
