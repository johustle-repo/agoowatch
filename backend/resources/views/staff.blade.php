<x-layout title="My tasks" subtitle="Roads that need someone to look at them, and the reports you have sent.">
    <div id="live-staff" data-live class="grid items-start gap-6 lg:grid-cols-3">
        <section class="card lg:col-span-2">
            <h2 class="h2">Roads to check ({{ $roads->count() }})</h2>
            @if ($roads->isEmpty())
                <p>No affected roads, and every road has a current status.</p>
            @endif
            <ul class="divide-y divide-slate-200">
                @foreach ($roads as $road)
                    <li class="flex flex-wrap items-center gap-3 py-4 first:pt-0 last:pb-0">
                        <div class="min-w-56 grow basis-0">
                            <p class="flex flex-wrap items-center gap-2"><b class="text-lg text-navy">{{ $road['name'] }}</b> <x-badge :status="$road['status']" :label="$road['status_label']" /> @if ($road['is_demo'])<x-demo />@endif</p>
                            <p class="mt-1 text-slate-700">{{ $road['reason'] }}</p>
                        </div>
                        <a class="btn" href="{{ route('roads.show', $road['id']) }}#report" aria-label="Report condition of {{ $road['name'] }}">Report condition</a>
                    </li>
                @endforeach
            </ul>
            <p class="mt-5 border-t border-slate-200 pt-4 text-slate-700">Another road? <a class="link" href="{{ route('dashboard') }}#roads">Choose it from all roads</a></p>
        </section>
        <section class="card">
            <h2 class="h2">My recent reports</h2>
            @if ($reports->isEmpty())<p>You have not reported a road yet.</p>@endif
            <ul>@foreach ($reports as $report)<x-report-item :$report />@endforeach</ul>
        </section>
    </div>
</x-layout>
