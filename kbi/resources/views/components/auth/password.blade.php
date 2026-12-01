{{-- Password input with a show / hide toggle. Usage: <x-auth.password id="login-password" model="password" autocomplete="current-password" /> --}}
@props(['id', 'model', 'autocomplete'])
<div class="relative" x-data="{ show: false }">
    <input id="{{ $id }}" type="password" :type="show ? 'text' : 'password'" wire:model="{{ $model }}" class="input !pr-12"
           autocomplete="{{ $autocomplete }}" required
           @error($model) aria-invalid="true" aria-describedby="{{ $id }}-error" @enderror {{ $attributes }}>
    <button type="button" class="auth-eye" @click="show = !show" :aria-pressed="show.toString()"
            :aria-label="show ? @js(__('Hide password')) : @js(__('Show password'))" aria-label="{{ __('Show password') }}">
        <span x-show="!show">{{ icon_svg('eye', 'h-[18px] w-[18px]') }}</span>
        <span x-show="show" x-cloak>{{ icon_svg('eye-off', 'h-[18px] w-[18px]') }}</span>
    </button>
</div>
