@props(['status'])
{{-- Decorative river scene from the logo. The water height follows the status: below the road, at its edge, or over it. --}}
@php
    [$sky, $water] = match ($status) {
        'normal' => ['#dcf1f5', 246],
        'alert' => ['#d3e2e9', 214],
        'critical' => ['#c2d0da', 176],
        default => ['#e4ebef', 246],
    };
    $known = $status !== 'unknown';
    $wave = fn ($y) => "M0 $y q20 -9 40 0 t40 0 t40 0 t40 0 t40 0 t40 0 t40 0 t40 0 t40 0 t40 0 t40 0 t40 0 t40 0 t40 0 t40 0 t40 0 V300 H0Z";
@endphp
<svg aria-hidden="true" viewBox="0 0 640 300" preserveAspectRatio="xMidYMax slice" {{ $attributes }}>
    <path fill="{{ $sky }}" d="M0 0h640v300H0z"/>
    @if ($status === 'normal')
        <g stroke="#f49401" stroke-width="9" stroke-linecap="round"><path d="M400 18v14M352 34l9 12M448 34l-9 12M322 72l14 6M478 72l-14 6"/></g><circle cx="400" cy="94" r="42" fill="#f49401"/>
    @else
        <g fill="{{ $status === 'critical' ? '#8da1b0' : '#ffffff' }}"><path d="M330 78a24 24 0 0 1 24-24 34 34 0 0 1 64-6 26 26 0 0 1 28 30 18 18 0 0 1-4 0H334z"/><path d="M60 62a18 18 0 0 1 18-18 26 26 0 0 1 48-4 20 20 0 0 1 20 22z"/></g>
        @if ($known)<g stroke="#5e8ba3" stroke-width="4" stroke-linecap="round"><path d="M350 94l-7 18M378 94l-7 18M406 94l-7 18M434 94l-7 18M78 78l-7 18M106 78l-7 18M134 78l-7 18"/></g>@endif
    @endif
    <path fill="{{ $known ? '#6db39d' : '#b7c6c9' }}" d="M0 178c60-50 120-66 190-34s130 6 190-14 150-20 260 26v144H0z"/>
    <path fill="{{ $known ? '#026e58' : '#93a8ac' }}" d="M0 206c70-52 130-48 200-22s130 12 210 4 160-6 230 4v108H0z"/>
    <path fill="#fff" d="M556 134h52v48h-52z"/><path fill="#012a4c" d="M548 136l34-28 34 28z"/><path fill="#0097a7" d="M566 146h13v13h-13zM587 146h13v13h-13z"/><path fill="#f49401" d="M577 164h12v18h-12z"/>
    <path fill="#d9c79c" d="M290 300l62-96h288v96z"/>
    <path fill="#012a4c" d="M370 182h270v26H348z"/>
    <path stroke="#fff" stroke-width="4" stroke-dasharray="26 18" d="M376 195h264"/>
    @if ($status === 'normal')
        <path fill="#f49401" d="M430 180v-15l12-2 11-15h32l13 15 14 3v14z"/><path fill="#dcf1f5" d="M449 162l8-10h9v10zM470 152h12l8 10h-20z"/><g fill="#012a4c" stroke="#fff" stroke-width="3"><circle cx="446" cy="181" r="7"/><circle cx="496" cy="181" r="7"/></g>
    @elseif ($status === 'alert')
        <path stroke="#012a4c" stroke-width="5" d="M450 188v-30"/><path fill="#f49401" stroke="#012a4c" stroke-width="4" stroke-linejoin="round" d="M450 112l28 48h-56z"/><path stroke="#012a4c" stroke-width="5" stroke-linecap="round" d="M450 130v13M450 152v.01"/>
    @elseif ($status === 'critical')
        <path stroke="#012a4c" stroke-width="6" d="M424 192v-58M506 192v-58"/><path fill="#fff" stroke="#b91c1c" stroke-width="4" d="M408 132h114v24H408z"/><path fill="#b91c1c" d="M424 132h16l-14 24h-16zM456 132h16l-14 24h-16zM488 132h16l-14 24h-16z"/>
    @endif
    <path fill="#fff" stroke="#012a4c" stroke-width="4" d="M168 112h26v190h-26z"/>
    <path fill="#15803d" d="M170 226h22v74h-22z"/><path fill="#f49401" d="M170 192h22v34h-22z"/><path fill="#b91c1c" d="M170 114h22v78h-22z"/>
    <path stroke="#fff" stroke-width="3" d="M170 130h12M170 148h12M170 166h12M170 184h12M170 202h12M170 220h12M170 238h12"/>
    <rect x="152" y="80" width="58" height="36" rx="7" fill="#012a4c"/>
    @if ($known)
        <circle cx="181" cy="104" r="4" fill="#fff"/><g fill="none" stroke-linecap="round" stroke-width="5"><path stroke="#fff" d="M170 95a16 16 0 0 1 22 0"/><path stroke="#f49401" d="M160 68a31 31 0 0 1 42 0M148 54a48 48 0 0 1 66 0"/></g>
    @else
        <path stroke="#fff" stroke-width="5" stroke-linecap="round" d="M173 90l16 16M189 90l-16 16"/>
    @endif
    <path fill="{{ $known ? '#0097a7' : '#8fb3ba' }}" fill-opacity=".86" d="{{ $wave($water) }}"/>
    <path fill="{{ $known ? '#00798a' : '#7ba2aa' }}" fill-opacity=".8" d="{{ $wave($water + 28) }}"/>
</svg>
