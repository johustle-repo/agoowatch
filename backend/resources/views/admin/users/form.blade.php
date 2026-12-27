<x-layout :title="$user->exists ? 'Edit user' : 'Add user'">
    <form method="post" action="{{ $user->exists ? route('admin.users.update', $user) : route('admin.users.store') }}" class="card max-w-xl space-y-4">
        @csrf @if ($user->exists) @method('put') @endif
        <x-input name="name" label="Name" :value="$user->name" maxlength="120" required />
        <x-input name="email" label="Email" type="email" :value="$user->email" autocomplete="off" required />
        <x-field name="role" label="Role"><select id="role" name="role" class="input">@foreach (\App\Enums\Role::cases() as $role)<option value="{{ $role->value }}" @selected(old('role', $user->role->value) === $role->value)>{{ $role->label() }}</option>@endforeach</select></x-field>
        <x-input name="password" :label="$user->exists ? 'New password (optional)' : 'Password'" type="password" autocomplete="new-password" :required="! $user->exists" hint="At least 10 characters, with letters and numbers." />
        <x-input name="password_confirmation" label="Repeat password" type="password" autocomplete="new-password" :required="! $user->exists" />
        <label class="flex min-h-11 items-center gap-2"><input type="checkbox" name="is_active" value="1" class="size-5" @checked(old('_token') ? old('is_active') : $user->is_active)> Account is active</label>
        <button class="btn">Save user</button>
    </form>
</x-layout>
