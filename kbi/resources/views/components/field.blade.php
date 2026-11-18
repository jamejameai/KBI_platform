{{-- Label + control + inline error. Usage: <x-field label="Name" for="name" error="name"> <input …> </x-field> --}}
@props(['label' => null, 'for' => null, 'error' => null, 'hint' => null])
<div {{ $attributes }}>
    @if ($label)
        <label @if ($for) for="{{ $for }}" @endif class="label">{{ $label }}</label>
    @endif
    {{ $slot }}
    @if ($error)
        @error($error)<p class="error" id="{{ $for ?? $error }}-error">{{ $message }}</p>@enderror
    @endif
    @if ($hint)
        <p class="hint">{{ $hint }}</p>
    @endif
</div>
