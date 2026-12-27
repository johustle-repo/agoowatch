<x-layout title="Roads and routes">
    <x-slot:actions><a class="btn" href="{{ route('admin.roads.create') }}"><x-icon name="plus" />Add road</a></x-slot:actions>
    <div class="card overflow-x-auto"><table class="table">
        <thead><tr><th scope="col">Road</th><th scope="col">Status</th><th scope="col">Reason</th></tr></thead>
        <tbody>
        @forelse ($roads as $road)
            <tr>
                <td><a class="link" href="{{ route('admin.roads.edit', $road['id']) }}">{{ $road['name'] }}</a> @if ($road['is_demo'])<x-demo />@endif</td>
                <td><x-badge :status="$road['status']" :label="$road['status_label']" /></td>
                <td>{{ $road['reason'] }}</td>
            </tr>
        @empty<tr><td colspan="3">No roads yet.</td></tr>@endforelse
        </tbody>
    </table></div>
</x-layout>
