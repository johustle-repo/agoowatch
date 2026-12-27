<?php

namespace App\Http\Controllers;

use App\Services\MobileApp;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Validation\ValidationException;

class LoginController extends Controller
{
    public function create(MobileApp $app)
    {
        return view('login', ['app' => $app->download()]);
    }

    public function store(Request $request)
    {
        $data = $request->validate(['email' => ['required', 'string', 'email'], 'password' => ['required', 'string', 'max:255']]);
        if (! Auth::attempt([...$data, 'is_active' => true], $request->boolean('remember'))) {
            throw ValidationException::withMessages(['email' => 'These credentials do not match an active account.']);
        }
        $request->session()->regenerate();

        return redirect()->intended(route($request->user()->role->homeRoute()));
    }

    public function destroy(Request $request)
    {
        Auth::guard('web')->logout();
        $request->session()->invalidate();
        $request->session()->regenerateToken();

        return redirect()->route('home');
    }
}
