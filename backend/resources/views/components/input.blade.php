@props(['name', 'label', 'value' => null, 'hint' => null])
<x-field :$name :$label :$hint>
    <input id="{{ $name }}" name="{{ $name }}" @if ($attributes->get('type') !== 'password') value="{{ old($name, $value) }}" @endif {{ $attributes->merge(['type' => 'text'])->class('input') }}>
</x-field>
