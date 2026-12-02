@props(['icon' => 'layers', 'title', 'text' => null])
<div {{ $attributes->merge(['class' => 'flex flex-col items-center text-center py-14 px-6']) }}>
    <span class="inline-flex text-muted mb-3">{{ icon_svg($icon, 'h-6 w-6') }}</span>
    <p class="section-title">{{ $title }}</p>
    @if ($text)
        <p class="mt-1 text-[15px] text-muted max-w-sm">{{ $text }}</p>
    @endif
    @if (! $slot->isEmpty())
        <div class="mt-5">{{ $slot }}</div>
    @endif
</div>
