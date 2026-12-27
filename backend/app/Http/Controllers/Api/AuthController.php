<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Validation\ValidationException;

class AuthController extends Controller
{
    public function login(Request $request)
    {
        $data = $request->validate([
            'email' => ['required', 'string', 'email', 'max:255'],
            'password' => ['required', 'string', 'max:255'],
            'device_name' => ['required', 'string', 'max:100'],
        ]);
        $user = User::where('email', $data['email'])->first();
        // Always run one hash check so timing does not reveal which emails exist.
        $valid = Hash::check($data['password'], $user->password ?? '$2y$12$'.str_repeat('a', 53));
        if (! $user || ! $valid || ! $user->is_active) {
            throw ValidationException::withMessages(['email' => 'These credentials do not match an active account.']);
        }

        return ['data' => ['token' => $user->createToken($data['device_name'])->plainTextToken, 'user' => $this->user($user)]];
    }

    public function me(Request $request)
    {
        return ['data' => $this->user($request->user())];
    }

    public function logout(Request $request)
    {
        $request->user()->currentAccessToken()->delete();

        return response()->noContent();
    }

    private function user(User $user): array
    {
        return ['id' => $user->id, 'name' => $user->name, 'email' => $user->email, 'role' => $user->role->value];
    }
}
