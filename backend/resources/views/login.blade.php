<x-layout title="Staff sign in" plain>
    <div class="grid min-h-screen bg-white lg:grid-cols-2">
        <div class="relative hidden flex-col overflow-hidden bg-[#dcf1f5] lg:flex">
            <div class="relative z-10 p-12 xl:p-16">
                <a href="{{ route('home') }}" class="inline-flex items-center gap-4"><img src="/logo.png" alt="" width="72" height="72" class="size-18"><span class="text-3xl font-bold text-navy">AgooWatch</span></a>
                <p class="mt-8 max-w-md text-3xl leading-snug font-bold text-balance text-navy">Your road reports help Agoo travel safely.</p>
            </div>
            <x-scene status="normal" class="mt-auto w-full" />
        </div>
        <main id="main" class="flex flex-col px-5 py-6 sm:px-10">
            <a href="{{ route('home') }}" class="link inline-flex min-h-11 items-center gap-2 self-start"><x-icon name="back" />Back to AgooWatch</a>
            <div class="mx-auto flex w-full max-w-md grow flex-col justify-center py-8">
                <img src="/logo.png" alt="" width="88" height="88" class="mb-5 size-22 lg:hidden">
                <h1 class="text-3xl font-bold text-navy">Staff sign in</h1>
                <p class="mt-2 text-slate-600">For responders and administrators. You can check flood conditions without an account.</p>
                <form method="post" action="{{ route('login') }}" class="mt-8 space-y-5" data-busy="Signing in…">
                    @csrf
                    <x-field name="email" label="Email">
                        <div class="relative">
                            <x-icon name="mail" class="pointer-events-none absolute top-3.5 left-3.5 text-slate-500" />
                            <input id="email" name="email" type="email" value="{{ old('email') }}" autocomplete="username" required @error('email') aria-invalid="true" @enderror @if (! old('email')) autofocus @endif class="input min-h-12 pl-11">
                        </div>
                    </x-field>
                    <x-field name="password" label="Password">
                        <div class="relative">
                            <x-icon name="lock" class="pointer-events-none absolute top-3.5 left-3.5 text-slate-500" />
                            <input id="password" name="password" type="password" autocomplete="current-password" required @if (old('email')) autofocus @endif class="input min-h-12 pr-20 pl-11">
                            <button type="button" hidden data-reveal="password" aria-pressed="false" aria-label="Show password" class="absolute inset-y-0 right-0 cursor-pointer rounded-lg px-4 font-semibold text-brand">Show</button>
                        </div>
                    </x-field>
                    <label class="flex min-h-11 items-center gap-3"><input type="checkbox" name="remember" value="1" class="size-5 accent-brand"> Keep me signed in on this device</label>
                    <button class="btn min-h-12 w-full text-lg">Sign in</button>
                </form>
                <p class="mt-6 text-sm text-slate-600">Forgot your password or need an account? Ask your AgooWatch administrator.</p>
                @if ($app)
                    <a href="{{ route('home') }}#app" class="mt-6 flex items-center gap-4 rounded-xl bg-mist p-4 hover:bg-[#dcf1f5]">
                        <x-icon name="device" width="30" height="30" class="text-brand" />
                        <span><b class="block text-navy">Working in the field?</b><span class="text-sm text-slate-700">Get the Android app and report from your phone.</span></span>
                    </a>
                @endif
            </div>
        </main>
    </div>
</x-layout>
