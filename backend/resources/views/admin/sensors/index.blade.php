<x-layout title="Sensors and thresholds">
    <x-slot:actions><a class="btn" href="{{ route('admin.sensors.create') }}"><x-icon name="plus" />Add sensor</a></x-slot:actions>
    <div class="card overflow-x-auto"><table class="table">
        <thead><tr><th scope="col">Sensor</th><th scope="col">Status</th><th scope="col">Latest level</th><th scope="col">Last contact</th><th scope="col">Thresholds</th></tr></thead>
        <tbody>
        @forelse ($sensors as $s)
            <tr>
                <td><a class="link" href="{{ route('admin.sensors.edit', $s['id']) }}">{{ $s['name'] }}</a> @if ($s['is_demo'])<x-demo />@endif<br>{{ $s['code'] }}</td>
                <td>@if ($s['is_active'])<x-badge :status="$s['status']" :label="$s['status_label']" />@else Deactivated @endif</td>
                <td>{{ $s['latest_reading'] ? $s['latest_reading']['level_label'] : 'None' }}</td>
                <td><x-time :at="$s['last_seen_at']" /></td>
                <td>{{ $s['threshold'] ? $s['threshold']['alert_level_cm'].' / '.$s['threshold']['critical_level_cm'].' cm' : ($s['uses_flood_switches'] ? 'Flood switches' : 'Not set') }}</td>
            </tr>
        @empty<tr><td colspan="5">No sensors yet.</td></tr>@endforelse
        </tbody>
    </table></div>
    <section class="card mt-6">
        <h2 class="h2 mb-1">Default thresholds</h2>
        <p class="mb-3">Used by sensors without their own thresholds. @unless ($default)<b>Not set, so those sensors are not classified.</b>@endunless Set these from local flood guidance.</p>
        <form method="post" action="{{ route('admin.thresholds.default') }}" class="grid items-end gap-4 sm:grid-cols-3">
            @csrf @method('put')
            <x-input name="alert_level_cm" label="Alert from (cm)" type="number" step="0.01" min="0.01" :value="$default?->alert_level_cm" required />
            <x-input name="critical_level_cm" label="Critical from (cm)" type="number" step="0.01" min="0.01" :value="$default?->critical_level_cm" required />
            <button class="btn">Save defaults</button>
        </form>
    </section>
</x-layout>
