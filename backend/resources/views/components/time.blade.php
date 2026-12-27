@props(['at'])
@if ($at)@php $t = \Illuminate\Support\Carbon::parse($at)->tz(config('agoowatch.display_timezone')); @endphp<time datetime="{{ $t->toIso8601String() }}">{{ $t->format('M j, Y g:i A') }} PHT</time>@else<span>No data</span>@endif
