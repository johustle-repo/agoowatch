<?php

namespace App\Http\Controllers\Admin;

use App\Enums\Role;
use App\Http\Controllers\Controller;
use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;
use Illuminate\Validation\Rules\Password;
use Illuminate\Validation\ValidationException;

class UserController extends Controller
{
    public function index()
    {
        return view('admin.users.index', ['users' => User::orderBy('name')->paginate(25)]);
    }

    public function create()
    {
        return view('admin.users.form', ['user' => new User]);
    }

    public function edit(User $user)
    {
        return view('admin.users.form', compact('user'));
    }

    public function store(Request $request)
    {
        return $this->save($request, new User);
    }

    public function update(Request $request, User $user)
    {
        return $this->save($request, $user);
    }

    private function save(Request $request, User $user)
    {
        $data = $request->validate([
            'name' => ['required', 'string', 'max:120'],
            'email' => ['required', 'string', 'email', 'max:255', Rule::unique('users')->ignore($user)],
            'role' => ['required', Rule::enum(Role::class)],
            'password' => [$user->exists ? 'nullable' : 'required', 'string', 'confirmed', 'max:72', Password::min(10)->letters()->numbers()],
        ]);
        $active = $request->boolean('is_active');
        // Admins cannot lock themselves out, so at least one active admin always remains.
        if ($user->is($request->user()) && ($data['role'] !== Role::Admin->value || ! $active)) {
            throw ValidationException::withMessages(['role' => 'You cannot remove your own administrator access.']);
        }
        $changed = $user->exists && ($user->role->value !== $data['role'] || $user->is_active !== $active || ! empty($data['password']));
        $user->fill(['name' => $data['name'], 'email' => $data['email']]);
        if (! empty($data['password'])) {
            $user->password = $data['password'];
        }
        $user->forceFill(['role' => $data['role'], 'is_active' => $active])->save();
        if ($changed) {
            $user->tokens()->delete();
        }

        return redirect()->route('admin.users.index')->with('ok', 'User saved.');
    }
}
