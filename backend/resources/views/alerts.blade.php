<x-layout title="Flood alerts">
    <nav aria-label="Filter alerts" class="mb-5 flex gap-2 border-b border-slate-300">
        @foreach ([null => 'All', 'active' => 'Active', 'resolved' => 'Resolved'] as $value => $label)
            <a href="{{ route('alerts', array_filter(['status' => $value])) }}" @if (($filter ?? '') === (string) $value) aria-current="page" @endif class="tab">{{ $label }}</a>
        @endforeach
    </nav>
    <div id="live">
        <section class="card mb-4">
            @forelse ($alerts as $alert)<x-alert-item :$alert />@empty<p class="flex items-center gap-3"><span class="disc bg-slate-200 text-slate-600"><x-icon name="bell" /></span>No alerts to show.</p>@endforelse
        </section>
        {{ $alerts->links() }}
    </div>
</x-layout>
