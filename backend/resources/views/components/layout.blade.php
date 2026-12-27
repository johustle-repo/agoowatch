@props(['title', 'subtitle' => null, 'bare' => false, 'wide' => false, 'plain' => false])
@php
    $menu = ['home' => ['Home', 'home'], 'dashboard' => ['Dashboard', 'chart'], 'map' => ['Live map', 'map'], 'alerts' => ['Alerts', 'bell']];
    if (auth()->user()?->hasRole(\App\Enums\Role::Staff)) {
        $menu = ['staff.home' => ['My tasks', 'tasks']] + array_slice($menu, 1);
    }
@endphp
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <meta name="description" content="Water levels, flood alerts and road conditions for Agoo, La Union.">
    <title>{{ $title }} | AgooWatch</title>
    <meta name="theme-color" content="#012a4c">
    <link rel="icon" href="/favicon.ico" sizes="any">
    <link rel="apple-touch-icon" href="/apple-touch-icon.png">
    @vite(['resources/css/app.css', 'resources/js/app.js'])
</head>
<body class="flex min-h-screen flex-col bg-mist text-slate-900" data-poll-seconds="{{ config('agoowatch.poll_seconds') }}">
<a href="#main" class="sr-only focus:not-sr-only focus:bg-white focus:p-3">Skip to content</a>
@if ($plain)
{{ $slot }}
@else
<header class="relative z-50 bg-navy text-white">
    <div class="mx-auto flex max-w-7xl flex-wrap items-center gap-x-6 px-4 py-2">
        <a href="{{ route('home') }}" class="flex items-center gap-3 py-1.5">
            <img src="/logo.png" alt="" width="48" height="48" class="size-12 rounded-full bg-white p-0.5"><span><span class="block text-lg leading-tight font-bold">AgooWatch</span><span class="block text-xs text-slate-200 lg:hidden xl:block">Flood and road monitoring</span></span>
        </a>
        <nav aria-label="Main" class="hidden gap-1 lg:flex">
            @foreach ($menu as $route => [$label, $icon])
                <a href="{{ route($route) }}" @if (request()->routeIs($route)) aria-current="page" @endif class="nav"><x-icon :name="$icon" />{{ $label }}</a>
            @endforeach
            @can('administer')
                <a href="{{ route('admin.home') }}" @if (request()->routeIs('admin.*')) aria-current="page" @endif class="nav"><x-icon name="gear" /><span class="hidden xl:inline">Administration</span><span class="xl:hidden">Admin</span></a>
            @endcan
        </nav>
        <div class="ml-auto hidden items-center gap-3 text-sm lg:flex">
            @auth
                <span class="hidden text-right leading-tight xl:block"><b class="block">{{ auth()->user()->name }}</b><span class="text-xs text-slate-200">{{ auth()->user()->role->label() }}</span></span>
                <form method="post" action="{{ route('logout') }}">@csrf<button class="min-h-11 cursor-pointer rounded-lg px-3 font-semibold hover:bg-white/15">Sign out</button></form>
            @else
                <a href="{{ route('login') }}" class="flex min-h-11 items-center rounded-lg px-3 gap-2 font-semibold hover:bg-white/15"><x-icon name="user" />Staff sign in</a>
            @endauth
        </div>
        <details data-menu class="ml-auto lg:hidden">
            <summary class="flex min-h-11 cursor-pointer list-none items-center gap-2 rounded-lg px-3 font-semibold hover:bg-white/15 [&::-webkit-details-marker]:hidden"><x-icon name="menu" width="24" height="24" />Menu</summary>
            <nav aria-label="Main" class="absolute inset-x-0 top-full space-y-1 bg-white p-3 text-slate-900 shadow-lg">
                @foreach ($menu as $route => [$label, $icon])
                    <a href="{{ route($route) }}" @if (request()->routeIs($route)) aria-current="page" @endif class="menu-item"><x-icon :name="$icon" />{{ $label }}</a>
                @endforeach
                @can('administer')
                    <a href="{{ route('admin.home') }}" @if (request()->routeIs('admin.*')) aria-current="page" @endif class="menu-item"><x-icon name="gear" />Administration</a>
                @endcan
                <div class="border-t border-slate-200 pt-1">
                    @auth
                        <form method="post" action="{{ route('logout') }}">@csrf<button class="menu-item w-full cursor-pointer"><x-icon name="user" /><span class="text-left">Sign out<span class="block text-sm font-normal text-slate-600">{{ auth()->user()->name }}, {{ auth()->user()->role->label() }}</span></span></button></form>
                    @else
                        <a href="{{ route('login') }}" class="menu-item"><x-icon name="user" />Staff sign in</a>
                    @endauth
                </div>
            </nav>
        </details>
    </div>
</header>
<div id="connection" hidden role="status" class="bg-amber-100 px-4 py-2 text-center text-sm font-semibold text-amber-950">
    Cannot reach the server. The information shown may be out of date.
</div>
<main id="main" class="w-full grow {{ $wide ? '' : 'mx-auto max-w-7xl px-4 py-6' }}">
    @if (request()->routeIs('admin.*'))
        <nav aria-label="Administration" class="mb-6 flex gap-2 overflow-x-auto border-b border-slate-300">
            <a href="{{ route('admin.home') }}" @if (request()->routeIs('admin.home')) aria-current="page" @endif class="tab">Overview</a>
            @foreach (['sensors' => 'Sensors and thresholds', 'roads' => 'Roads and routes', 'alerts' => 'Alerts', 'users' => 'Users'] as $key => $label)
                <a href="{{ route("admin.$key.index") }}" @if (request()->routeIs("admin.$key.*")) aria-current="page" @endif
                   class="tab">{{ $label }}</a>
            @endforeach
        </nav>
    @endif
    @unless ($bare)
        <div class="mb-5 flex flex-wrap items-center justify-between gap-3">
            <div>
                <h1 class="text-2xl font-bold text-navy sm:text-3xl">{{ $title }}</h1>
                @if ($subtitle)<p class="mt-1 text-slate-600">{{ $subtitle }}</p>@endif
            </div>
            {{ $actions ?? '' }}
        </div>
    @endunless
    @if (session('ok'))
        <p role="status" class="mb-4 rounded-lg border border-green-300 bg-green-50 p-3 text-green-900">{{ session('ok') }}</p>
    @endif
    @if (isset($errors) && $errors->any())
        <div role="alert" class="mb-4 rounded-lg border border-red-300 bg-red-50 p-3 text-red-900">
            @foreach ($errors->all() as $error)<p>{{ $error }}</p>@endforeach
        </div>
    @endif
    {{ $slot }}
</main>
<footer class="mt-8 bg-white">
    <div class="mx-auto flex max-w-7xl flex-col items-center gap-3 px-4 py-6 text-sm text-slate-600 sm:flex-row">
        <img src="/logo.png" alt="" width="40" height="40" class="size-10">
        <p><b class="text-navy">AgooWatch</b>, Agoo, La Union.<br>AgooWatch supports, and does not replace, official warnings. Follow instructions from local authorities.</p>
    </div>
</footer>
@endif
</body>
</html>
