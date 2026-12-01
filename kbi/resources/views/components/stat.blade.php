@props(['label', 'value', 'hint' => null, 'meta' => null, 'tone' => null, 'href' => null])
@php($toneClass = match ($tone) { 'positive' => 'text-positive', 'negative' => 'text-negative', default => 'text-ink' })
<{{ $href ? 'a' : 'div' }} @if ($href) href="{{ $href }}" wire:navigate @endif
    {{ $attributes->merge(['class' => 'card card-pad ring-1 ring-inset ring-black/[0.04] block'.($href ? ' transition-transform duration-[var(--duration-fast)] hover:-translate-y-0.5' : '')]) }}>
    <div class="flex items-baseline justify-between gap-2">
        <p class="text-[13px] font-medium text-muted">{{ $label }}</p>
        @if ($meta)
            <span class="text-[12px] font-medium tabular-nums text-muted shrink-0">{{ $meta }}</span>
        @endif
    </div>
    <p class="stat-value mt-2 {{ $toneClass }}">{{ $value }}</p>
    @if ($hint)
        <p class="mt-1.5 text-[12.5px] text-muted leading-snug">{{ $hint }}</p>
    @endif
    {{ $slot }}
</{{ $href ? 'a' : 'div' }}>
