@props(['icon' => 'layers', 'title', 'text' => null])
<div {{ $attributes->merge(['class' => 'flex flex-col items-center text-center py-14 px-6']) }}>
    <span class="grid place-items-center h-12 w-12 rounded-full bg-mist text-muted mb-4">{{ icon_svg($icon, 'h-5 w-5') }}</span>
    <p class="section-title">{{ $title }}</p>
    @if ($text)
        <p class="mt-1 text-[15px] text-muted max-w-sm">{{ $text }}</p>
    @endif
    @if (! $slot->isEmpty())
        <div class="mt-5">{{ $slot }}</div>
    @endif
</div>
