{{--
    KBI AI avatar — "Angkor Intelligence": three Angkor towers drawn as tiers, crowned by a glowing
    intelligence node. Original artwork. Pass :thinking="true" to animate a scan through the towers.
--}}
@props(['size' => 40, 'thinking' => false, 'label' => null])
@php($id = 'kai'.\Illuminate\Support\Str::lower(\Illuminate\Support\Str::random(6)))
<svg {{ $attributes->merge(['class' => 'ai-avatar shrink-0']) }} width="{{ $size }}" height="{{ $size }}" viewBox="0 0 64 64"
     data-state="{{ $thinking ? 'thinking' : 'idle' }}"
     @if ($label) role="img" aria-label="{{ $label }}" @else aria-hidden="true" focusable="false" @endif>
    <defs>
        <linearGradient id="{{ $id }}b" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#24352b"/><stop offset="1" stop-color="#0f1511"/></linearGradient>
        <linearGradient id="{{ $id }}g" x1="0" y1="1" x2="0" y2="0"><stop offset="0" stop-color="#2f9e5c"/><stop offset="1" stop-color="#a6eabb"/></linearGradient>
        <radialGradient id="{{ $id }}h" cx=".28" cy=".08" r=".95"><stop offset="0" stop-color="#fff" stop-opacity=".18"/><stop offset=".55" stop-color="#fff" stop-opacity="0"/></radialGradient>
        <radialGradient id="{{ $id }}n"><stop offset="0" stop-color="#b8f5cc" stop-opacity=".8"/><stop offset="1" stop-color="#b8f5cc" stop-opacity="0"/></radialGradient>
        <linearGradient id="{{ $id }}s" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="0"/><stop offset=".5" stop-color="#fff" stop-opacity=".7"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient>
        <mask id="{{ $id }}m" maskUnits="userSpaceOnUse" x="0" y="0" width="64" height="64">
            <rect width="64" height="64" fill="#fff"/>
            <path d="M0 40h64M0 34h64M0 28.5h64M0 23.5h64" stroke="#000" stroke-width="1.7"/>
        </mask>
        <clipPath id="{{ $id }}c">
            <path d="M22.5 46.5C21 37 24 27 32 15.5 40 27 43 37 41.5 46.5Z"/>
            <path d="M10.5 46.5C9.8 41 11.4 35.6 15.5 29.5 19.6 35.6 21.2 41 20.5 46.5Z"/>
            <path d="M43.5 46.5C42.8 41 44.4 35.6 48.5 29.5 52.6 35.6 54.2 41 53.5 46.5Z"/>
        </clipPath>
    </defs>
    <rect width="64" height="64" rx="19" fill="url(#{{ $id }}b)"/>
    <rect width="64" height="64" rx="19" fill="url(#{{ $id }}h)"/>
    <rect x=".5" y=".5" width="63" height="63" rx="18.5" fill="none" stroke="#fff" stroke-opacity=".09"/>
    <g mask="url(#{{ $id }}m)" fill="url(#{{ $id }}g)">
        <path d="M22.5 46.5C21 37 24 27 32 15.5 40 27 43 37 41.5 46.5Z"/>
        <path opacity=".55" d="M10.5 46.5C9.8 41 11.4 35.6 15.5 29.5 19.6 35.6 21.2 41 20.5 46.5Z"/>
        <path opacity=".55" d="M43.5 46.5C42.8 41 44.4 35.6 48.5 29.5 52.6 35.6 54.2 41 53.5 46.5Z"/>
    </g>
    <g clip-path="url(#{{ $id }}c)"><rect class="ai-avatar-scan" x="0" y="34" width="64" height="16" fill="url(#{{ $id }}s)"/></g>
    <rect x="8" y="48.5" width="48" height="3" rx="1.5" fill="#e6f4ea" opacity=".9"/>
    <circle class="ai-avatar-halo" cx="32" cy="10.5" r="7" fill="url(#{{ $id }}n)"/>
    <circle cx="32" cy="10.5" r="2.7" fill="#e3fcec"/>
</svg>
