@props(['size' => 36, 'wordmark' => false])
<span {{ $attributes->merge(['class' => 'inline-flex items-center gap-2.5']) }}>
    <img src="{{ asset('images/kbi-logo-192.png') }}" alt="KBI" width="{{ $size }}" height="{{ $size }}" class="shrink-0 mix-blend-multiply" style="width: {{ $size }}px; height: {{ $size }}px" decoding="async">
    @if ($wordmark)
        <span class="leading-tight">
            <span class="block text-[15px] font-bold tracking-tight">KBI</span>
            <span class="block text-[11px] text-muted -mt-0.5">Khmer Business Intelligence</span>
        </span>
    @endif
</span>
