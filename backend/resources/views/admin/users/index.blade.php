<x-layout title="Users">
    <x-slot:actions><a class="btn" href="{{ route('admin.users.create') }}"><x-icon name="plus" />Add user</a></x-slot:actions>
    <div class="card mb-4 overflow-x-auto"><table class="table">
        <thead><tr><th scope="col">Name</th><th scope="col">Email</th><th scope="col">Role</th><th scope="col">Account</th></tr></thead>
        <tbody>@foreach ($users as $user)
            <tr><td><a class="link" href="{{ route('admin.users.edit', $user) }}">{{ $user->name }}</a></td><td>{{ $user->email }}</td><td>{{ $user->role->label() }}</td><td>{{ $user->is_active ? 'Active' : 'Deactivated' }}</td></tr>
        @endforeach</tbody>
    </table></div>
    {{ $users->links() }}
</x-layout>
