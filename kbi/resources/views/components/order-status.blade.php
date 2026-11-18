@props(['status'])
@php
    $s = $status instanceof \App\Enums\OrderStatus ? $status : \App\Enums\OrderStatus::from($status);
    $cls = match ($s) {
        \App\Enums\OrderStatus::New => 'badge-dark',
        \App\Enums\OrderStatus::Ready => 'badge-positive',
        \App\Enums\OrderStatus::Completed, \App\Enums\OrderStatus::Served => '',
        \App\Enums\OrderStatus::Rejected, \App\Enums\OrderStatus::Cancelled => 'badge-negative',
        default => '',
    };
@endphp
<span {{ $attributes->merge(['class' => 'badge '.$cls]) }}>
    @if ($s === \App\Enums\OrderStatus::New)<span class="dot bg-leaf animate-[pulse-soft_1.6s_ease-in-out_infinite]"></span>@endif
    {{ $s->label() }}
</span>
