<x-layout :title="$sensor->exists ? 'Edit sensor' : 'Add sensor'">
    @if (session('device_key'))
        <section class="card mb-5 border-2 border-amber-500">
            <h2 class="h2 mb-1">Device key</h2>
            <p>Copy this into the sensor now. It will not be shown again.</p>
            <code class="mt-2 block rounded bg-slate-100 p-3 break-all select-all">{{ session('device_key') }}</code>
        </section>
    @endif
    <div class="grid gap-5 lg:grid-cols-2">
        <form method="post" action="{{ $sensor->exists ? route('admin.sensors.update', $sensor) : route('admin.sensors.store') }}" class="card space-y-4">
            @csrf @if ($sensor->exists) @method('put') @endif
            @if ($sensor->is_demo)<p><x-demo /> This sensor only holds simulated readings.</p>@endif
            <x-input name="code" label="Code" :value="$sensor->code" maxlength="50" required hint="Letters, numbers, dashes and underscores." />
            <x-input name="name" label="Name" :value="$sensor->name" maxlength="120" required />
            <x-input name="description" label="Description (optional)" :value="$sensor->description" maxlength="500" />
            <div class="grid grid-cols-2 gap-4">
                <x-input name="latitude" label="Latitude" :value="$sensor->latitude" inputmode="decimal" required />
                <x-input name="longitude" label="Longitude" :value="$sensor->longitude" inputmode="decimal" required />
                <x-input name="alert_level_cm" label="Alert from (cm)" type="number" step="0.01" :value="$sensor->threshold?->alert_level_cm" />
                <x-input name="critical_level_cm" label="Critical from (cm)" type="number" step="0.01" :value="$sensor->threshold?->critical_level_cm" />
            </div>
            <p class="text-sm text-slate-600">Leave both thresholds empty to use the defaults.</p>
            @unless ($sensor->is_demo)<x-input name="firebase_device" label="Firebase device ID (optional)" :value="$sensor->firebase_device" maxlength="100" hint="Only for a device that writes to Firebase, for example sensor-node-01. Its flood switches set the status, so thresholds are not used." />@endunless
            <label class="flex min-h-11 items-center gap-2"><input type="checkbox" name="is_active" value="1" class="size-5" @checked(old('_token') ? old('is_active') : $sensor->is_active)> Active</label>
            <button class="btn">Save sensor</button>
        </form>
        <div class="space-y-5">
            <div>
                <p class="mb-2">Select the map to set the location.</p>
                <div data-map="point" data-center="{{ json_encode(config('agoowatch.map_center')) }}" class="isolate h-96 rounded-2xl shadow-sm" role="region" aria-label="Sensor location map"></div>
            </div>
            @if ($sensor->firebase_device)
                <form method="post" action="{{ route('admin.sensors.import', $sensor) }}" class="card">
                    @csrf
                    <h2 class="h2 mb-1">Readings from Firebase</h2>
                    <p class="my-2">New readings are copied every minute when the cron job is set up. Last reading: <x-time :at="$sensor->last_seen_at" />.</p>
                    <button class="btn-light">Fetch now</button>
                </form>
            @endif
            @if ($sensor->exists)
                <form method="post" action="{{ route('admin.sensors.key', $sensor) }}" class="card" data-confirm="Create a new key? The sensor stops working until it has the new key.">
                    @csrf
                    <h2 class="h2 mb-1">Replace device key</h2>
                    <p class="my-2">Use this if the key was lost or exposed.</p>
                    <button class="btn-light">Create new key</button>
                </form>
            @endif
        </div>
    </div>
</x-layout>
