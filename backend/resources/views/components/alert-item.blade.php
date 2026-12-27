@props(['alert'])
<article class="flex gap-3 border-b border-slate-200 py-4 first:pt-0 last:border-0 last:pb-0">
    <span class="disc {{ ! $alert['is_active'] ? 'bg-slate-200 text-slate-600' : ($alert['level'] === 'critical' ? 'bg-red-700 text-white' : 'bg-amber-200 text-amber-950') }}"><x-icon :name="$alert['is_active'] ? 'bell' : 'check'" /></span>
    <div class="min-w-0">
        <h3 class="font-bold text-navy">{{ $alert['title'] }}</h3>
        <p class="my-1 flex flex-wrap gap-2"><x-badge :status="$alert['level']" :label="$alert['level_label']" />@if ($alert['is_demo'])<x-demo />@endif @unless ($alert['is_active'])<span class="text-sm font-semibold text-slate-600">Resolved</span>@endunless</p>
        <p class="whitespace-pre-line">{{ $alert['message'] }}</p>
        <p class="mt-1 text-sm text-slate-600">
            {{ $alert['source'] === 'sensor' ? 'Automatic, from sensor data' : 'Published by an AgooWatch administrator' }}.
            Started <x-time :at="$alert['started_at']" />@if ($alert['resolved_at']), resolved <x-time :at="$alert['resolved_at']" />@endif
        </p>
    </div>
</article>
