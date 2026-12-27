@props(['name', 'label', 'hint' => null])
<div>
    <label for="{{ $name }}" class="mb-1 block font-semibold">{{ $label }}</label>
    {{ $slot }}
    @if ($hint)<p class="mt-1 text-sm text-slate-600">{{ $hint }}</p>@endif
    @error($name)<p class="mt-1 text-sm font-semibold text-red-700">{{ $message }}</p>@enderror
</div>
