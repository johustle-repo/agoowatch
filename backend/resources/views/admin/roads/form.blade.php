<x-layout :title="$road->exists ? 'Edit road' : 'Add road'">
    <div class="grid gap-5 lg:grid-cols-2">
        <form method="post" action="{{ $road->exists ? route('admin.roads.update', $road) : route('admin.roads.store') }}" class="card space-y-4">
            @csrf @if ($road->exists) @method('put') @endif
            @if ($road->is_demo)<p><x-demo /> Fictional road.</p>@endif
            <x-input name="name" label="Name" :value="$road->name" maxlength="120" required />
            <x-input name="description" label="Description (optional)" :value="$road->description" maxlength="500" />
            <x-field name="sensor_id" label="Related sensor">
                <select id="sensor_id" name="sensor_id" class="input">
                    <option value="">None</option>
                    @foreach ($sensors as $sensor)<option value="{{ $sensor->id }}" @selected(old('sensor_id', $road->sensor_id) == $sensor->id)>{{ $sensor->name }} ({{ $sensor->code }})</option>@endforeach
                </select>
            </x-field>
            <x-field name="unsafe_at" label="Mark potentially unsafe when the sensor reaches">
                <select id="unsafe_at" name="unsafe_at" class="input">
                    @foreach (['alert' => 'Alert level', 'critical' => 'Critical level'] as $value => $label)<option value="{{ $value }}" @selected(old('unsafe_at', $road->unsafe_at->value) === $value)>{{ $label }}</option>@endforeach
                </select>
            </x-field>
            <x-field name="geometry" label="Road line" hint="One latitude, longitude pair per line, in order. Select a few points along the road on the map, then select Follow streets.">
                <textarea id="geometry" name="geometry" rows="8" class="input font-mono text-sm" required>{{ old('geometry', collect($road->geometry)->map(fn ($p) => implode(', ', $p))->implode("\n")) }}</textarea>
            </x-field>
            <div class="flex flex-wrap gap-3"><button class="btn">Save road</button><button type="button" id="follow-streets" data-url="{{ route('admin.roads.follow') }}" class="btn-light">Follow streets</button><button type="button" id="undo-point" class="btn-light">Undo</button></div>
            <p id="line-status" role="status" class="font-semibold"></p>
        </form>
        <div data-map="line" data-center="{{ json_encode(config('agoowatch.map_center')) }}" class="isolate h-[32rem] rounded-2xl shadow-sm" role="region" aria-label="Road drawing map"></div>
    </div>
    @if ($road->exists)
        <section class="card mt-5">
            <h2 class="h2 mb-1">Alternative routes</h2>
            <p class="mb-3">A route is public only after you verify it, and only while current data shows no hazard on any of its roads.</p>
            @foreach ($alternatives as $route)
                <div class="flex flex-wrap items-center justify-between gap-3 border-t border-slate-200 py-3">
                    <div><b>{{ $route->name }}</b>: {{ $route->segments->pluck('name')->implode(', then ') }}<br>
                        @if ($route->verified_at)Verified <x-time :at="$route->verified_at" />@else<b>Not verified</b>@endif</div>
                    <div class="flex flex-wrap items-center gap-3">
                        <form method="post" action="{{ route('admin.alternatives.verify', $route) }}" class="flex flex-wrap items-center gap-3">
                            @csrf
                            @unless ($route->verified_at)<label class="flex items-center gap-2"><input type="checkbox" name="confirm" value="1" required class="size-5"> I checked that this route is usable</label>@endunless
                            <button class="btn-light">{{ $route->verified_at ? 'Remove verification' : 'Verify' }}</button>
                        </form>
                        <form method="post" action="{{ route('admin.alternatives.destroy', $route) }}" data-confirm="Delete this alternative route?">@csrf @method('delete')<button class="btn-light">Delete</button></form>
                    </div>
                </div>
            @endforeach
            <form method="post" action="{{ route('admin.alternatives.store', $road) }}" class="mt-3 space-y-4 border-t border-slate-200 pt-4">
                @csrf
                <h3 class="font-bold">Add an alternative route</h3>
                <p>Choose the roads in travel order. Together they must connect both ends of this road.</p>
                <div class="max-w-md"><label class="mb-1 block font-semibold" for="route_name">Route name</label><input id="route_name" name="name" maxlength="120" class="input" required></div>
                <div class="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
                    @for ($i = 0; $i < 4; $i++)
                        <div><label class="mb-1 block font-semibold" for="segment{{ $i }}">Road {{ $i + 1 }}@if ($i) (optional)@endif</label>
                        <select id="segment{{ $i }}" name="segments[]" class="input"><option value="">None</option>@foreach ($others as $other)<option value="{{ $other->id }}">{{ $other->name }}</option>@endforeach</select></div>
                    @endfor
                </div>
                <button class="btn">Add route</button>
            </form>
        </section>
        <form method="post" action="{{ route('admin.roads.destroy', $road) }}" class="mt-5" data-confirm="Delete this road with its reports and status history? This cannot be undone.">@csrf @method('delete')<button class="btn-light text-red-800">Delete road</button></form>
    @endif
</x-layout>
