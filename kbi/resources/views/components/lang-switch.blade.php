@props(['compact' => false])
@php($other = app()->getLocale() === 'km' ? 'en' : 'km')
<a href="{{ route('locale', $other) }}" {{ $attributes->merge(['class' => 'btn btn-ghost btn-sm']) }} hreflang="{{ $other }}"
   aria-label="{{ $other === 'km' ? 'ប្តូរទៅភាសាខ្មែរ' : 'Switch to English' }}">
    {{ icon_svg('globe', 'h-4 w-4') }}
    @unless ($compact)<span>{{ $other === 'km' ? 'ខ្មែរ' : 'English' }}</span>@endunless
</a>
