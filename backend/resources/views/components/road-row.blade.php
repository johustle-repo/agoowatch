@props(['road'])
<li class="min-w-0">
    <a href="{{ route('roads.show', $road['id']) }}" class="group flex items-center gap-3 rounded-xl p-3 hover:bg-mist">
        <span class="disc {{ match ($road['status']) { 'clear' => 'bg-green-100 text-green-800', 'potentially_unsafe' => 'bg-amber-200 text-amber-950', 'impassable' => 'bg-red-700 text-white', default => 'bg-slate-200 text-slate-700' } }}"><x-icon name="road" /></span>
        <span class="min-w-0 grow wrap-anywhere">
            <span class="font-semibold text-navy group-hover:underline">{{ $road['name'] }}</span> @if ($road['is_demo'])<x-demo />@endif
            <span class="block text-sm text-slate-600">{{ $road['reason'] }}</span>
        </span>
        <x-badge :status="$road['status']" :label="$road['status_label']" />
    </a>
</li>
