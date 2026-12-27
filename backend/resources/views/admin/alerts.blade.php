<x-layout title="Manage alerts">
    <x-slot:actions><a class="btn-light" href="{{ route('alerts') }}"><x-icon name="clock" />Alert history</a></x-slot:actions>
    <div class="grid items-start gap-6 lg:grid-cols-2">
    <form method="post" action="{{ route('admin.alerts.store') }}" class="card space-y-4">
        @csrf
        <h2 class="h2 mb-1">Publish an alert</h2>
        <p>Everyone sees this immediately. Publish only confirmed information, and name its source in the message.</p>
        <x-field name="level" label="Level"><select id="level" name="level" class="input"><option value="alert">Alert</option><option value="critical" @selected(old('level') === 'critical')>Critical</option></select></x-field>
        <x-input name="title" label="Title" maxlength="160" required />
        <x-field name="message" label="Message"><textarea id="message" name="message" rows="4" maxlength="1000" class="input" required>{{ old('message') }}</textarea></x-field>
        <button class="btn">Publish alert</button>
    </form>
    <section class="card">
        <h2 class="h2 mb-1">Active alerts</h2>
        <p>Sensor alerts close by themselves when the level returns to Normal.</p>
        @forelse ($alerts as $alert)
            <div class="flex flex-wrap items-start justify-between gap-3 border-t border-slate-200 py-3">
                <div class="max-w-2xl"><x-badge :status="$alert->level->value" :label="$alert->level->label()" /> @if ($alert->is_demo)<x-demo />@endif <b>{{ $alert->title }}</b><p class="whitespace-pre-line">{{ $alert->message }}</p></div>
                @if ($alert->source === 'manual')<form method="post" action="{{ route('admin.alerts.resolve', $alert) }}">@csrf<button class="btn-light">Resolve</button></form>@endif
            </div>
        @empty<p class="mt-2">None.</p>@endforelse
    </section>
    </div>
</x-layout>
