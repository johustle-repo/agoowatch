@props(['name'])
@php
    $path = [
        'home' => '<path d="M3 11l9-8 9 8v9a1 1 0 0 1-1 1h-5v-7H9v7H4a1 1 0 0 1-1-1z"/>',
        'menu' => '<path d="M4 6h16M4 12h16M4 18h16"/>',
        'tasks' => '<path d="M4 6l1.500 1.500L8 5M4 13l1.500 1.500L8 12M4 19.500h3M12 6.500h8M12 13h8M12 19.500h8"/>',
        'download' => '<path d="M12 4v11M7 11l5 5 5-5M4 20h16"/>',
        'device' => '<rect x="7" y="2" width="10" height="20" rx="2"/><path d="M11 18.500h2"/>',
        'chart' => '<path d="M4 20V10M10 20V4M16 20v-7M22 20H2"/>',
        'back' => '<path d="M19 12H5M11 6l-6 6 6 6"/>',
        'mail' => '<rect x="3" y="5" width="18" height="14" rx="2"/><path d="M3 8l9 6 9-6"/>',
        'lock' => '<rect x="5" y="11" width="14" height="10" rx="2"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/>',
        'phone' => '<path d="M5 4h4l2 5-2.500 1.500a11 11 0 0 0 5 5L15 13l5 2v4a2 2 0 0 1-2 2A15 15 0 0 1 3 6a2 2 0 0 1 2-2z"/>',
        'map' => '<path d="M9 4L3 6v14l6-2 6 2 6-2V4l-6 2zM9 4v14M15 6v14"/>',
        'bell' => '<path d="M6 16V11a6 6 0 0 1 12 0v5l2 2H4zM10 21h4"/>',
        'gear' => '<path d="M4 7h10M18 7h2M4 17h2M10 17h10"/><circle cx="16" cy="7" r="2"/><circle cx="8" cy="17" r="2"/>',
        'user' => '<circle cx="12" cy="8" r="4"/><path d="M4 21c1-5 4-7 8-7s7 2 8 7"/>',
        'drop' => '<path d="M12 3c4 5 6.500 8 6.500 11.500a6.500 6.500 0 0 1-13 0C5.500 11 8 8 12 3z"/>',
        'road' => '<path d="M8 3L3 21M16 3l5 18M12 4v3M12 11v3M12 18v3"/>',
        'route' => '<circle cx="6" cy="19" r="2"/><circle cx="18" cy="5" r="2"/><path d="M8 19h7a4 4 0 0 0 0-8H9a3 3 0 0 1 0-6h7"/>',
        'clock' => '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',
        'plus' => '<path d="M12 5v14M5 12h14"/>',
        'check' => '<path d="M5 13l4 4L19 7"/>',
        'warning' => '<path d="M12 4L2.500 20h19zM12 10v4M12 17v.01"/>',
        'cross' => '<path d="M6 6l12 12M18 6L6 18"/>',
        'question' => '<path d="M9 9a3 3 0 1 1 4 3c-1 .5-1 1-1 2M12 18v.01"/>',
    ][$name];
@endphp
<svg aria-hidden="true" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" {{ $attributes->class('shrink-0')->merge(['width' => 20, 'height' => 20]) }}>{!! $path !!}</svg>
