@props(['report', 'by' => false])
<li class="border-b border-slate-200 py-3 first:pt-0 last:border-0 last:pb-0">
    <p class="flex flex-wrap items-center gap-2">
        <x-badge :status="['passable' => 'clear', 'caution' => 'potentially_unsafe', 'impassable' => 'impassable'][$report['condition']]" :label="ucfirst($report['condition'])" />
        <a class="link" href="{{ route('roads.show', $report['road']['id']) }}">{{ $report['road']['name'] }}</a>
        @if ($report['road']['is_demo'])<x-demo />@endif
    </p>
    @if ($report['note'])<p class="mt-1 whitespace-pre-line">{{ $report['note'] }}</p>@endif
    <p class="mt-1 text-sm text-slate-600">@if ($by){{ $report['reported_by'] ?? 'A removed user' }}, @endif<x-time :at="$report['created_at']" /></p>
</li>
