@props(['label', 'value', 'hint' => null, 'tone' => null, 'href' => null])
@php($toneClass = match ($tone) { 'positive' => 'text-positive', 'negative' => 'text-negative', default => 'text-ink' })
<{{ $href ? 'a' : 'div' }} @if ($href) href="{{ $href }}" wire:navigate @endif
    {{ $attributes->merge(['class' => 'card card-pad block'.($href ? ' transition-transform duration-[var(--duration-fast)] hover:-translate-y-0.5' : '')]) }}>
    <p class="text-[13px] font-medium text-muted">{{ $label }}</p>
    <p class="stat-value mt-1.5 {{ $toneClass }}">{{ $value }}</p>
    @if ($hint)
        <p class="mt-1 text-[13px] text-muted">{{ $hint }}</p>
    @endif
    {{ $slot }}
</{{ $href ? 'a' : 'div' }}>
