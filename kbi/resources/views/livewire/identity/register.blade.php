@php
    $typeIcons = ['restaurant' => 'utensils', 'beverage' => 'cup-soda', 'grocery' => 'shopping-basket', 'retail' => 'store',
        'clothing' => 'shirt', 'electronics' => 'smartphone', 'salon' => 'scissors', 'services' => 'briefcase', 'other' => 'ellipsis'];
    $heading = $modal ? 'h2' : 'h1';
@endphp
<x-auth.card>
    <x-slot:media><x-auth.media :slides="$slides" :active="$activeSlide" /></x-slot:media>

    <div class="auth-panel">
        <x-auth.steps :step="$step" :labels="$stepLabels" />

        <form wire:submit="submit" class="auth-form-wrap" novalidate>
            {{-- A new key per step: Livewire inserts a fresh element, so it slides in from the direction of travel. --}}
            <div wire:key="reg-step-{{ $step }}" class="auth-step" data-dir="{{ $dir }}"
                 x-data x-init="if ({{ $step }} > 1 || '{{ $dir }}' === 'back') $nextTick(() => { if ($el.offsetParent) $el.querySelector('input')?.focus({ preventScroll: true }) })">
                @if ($step === 1)
                    <div class="auth-head">
                        <{{ $heading }} id="register-title" class="auth-title">{{ __('Create your business') }}</{{ $heading }}>
                        <p class="auth-sub">{{ __('Free to start. No card needed.') }}</p>
                    </div>
                    <div class="auth-form">
                        <x-field :label="__('Business name')" for="reg-business" error="business_name">
                            <input id="reg-business" wire:model="business_name" class="input" autocomplete="organization" required
                                   @error('business_name') aria-invalid="true" aria-describedby="reg-business-error" @enderror>
                        </x-field>
                        <fieldset>
                            <legend class="label">{{ __('Type of business') }}</legend>
                            <div class="auth-types">
                                @foreach ($types as $t)
                                    <label class="auth-type">
                                        {{-- Tapping a type swaps the video at once; the server follows with the same slide on the next request. --}}
                                        <input type="radio" name="reg-business-type" value="{{ $t->id }}" wire:model="business_type_id" class="sr-only"
                                               x-on:change="$el.closest('.auth-card').querySelector('.auth-media').dataset.active = '{{ $loop->index }}'">
                                        <span class="auth-type-tile">
                                            {{ icon_svg($typeIcons[$t->key] ?? 'store', 'h-[18px] w-[18px]') }}
                                            <span>{{ loc($t) }}</span>
                                        </span>
                                    </label>
                                @endforeach
                            </div>
                            @error('business_type_id')<p class="error">{{ $message }}</p>@enderror
                        </fieldset>
                    </div>
                @elseif ($step === 2)
                    <div class="auth-head">
                        <{{ $heading }} id="register-title" class="auth-title">{{ __('About you') }}</{{ $heading }}>
                        <p class="auth-sub">{{ __('So your team knows who you are.') }}</p>
                    </div>
                    <div class="auth-form">
                        <x-field :label="__('Your name')" for="reg-name" error="name">
                            <input id="reg-name" wire:model="name" class="input" autocomplete="name" required
                                   @error('name') aria-invalid="true" aria-describedby="reg-name-error" @enderror>
                        </x-field>
                        <x-field :label="__('Phone (optional)')" for="reg-phone" error="phone">
                            <input id="reg-phone" wire:model="phone" class="input" type="tel" autocomplete="tel" inputmode="tel"
                                   @error('phone') aria-invalid="true" aria-describedby="reg-phone-error" @enderror>
                        </x-field>
                    </div>
                @else
                    <div class="auth-head">
                        <{{ $heading }} id="register-title" class="auth-title">{{ __('Create your account') }}</{{ $heading }}>
                        <p class="auth-sub">{{ __('You will use this email to log in.') }}</p>
                    </div>
                    <div class="auth-form">
                        <x-field :label="__('Email')" for="reg-email" error="email">
                            <input id="reg-email" type="email" wire:model="email" class="input" autocomplete="email" inputmode="email" required
                                   @error('email') aria-invalid="true" aria-describedby="reg-email-error" @enderror>
                        </x-field>
                        <div>
                            <label for="reg-password" class="label">{{ __('Password') }}</label>
                            <x-auth.password id="reg-password" model="password" autocomplete="new-password" />
                            @error('password')<p class="error" id="reg-password-error">{{ $message }}</p>@enderror
                            <p class="hint">{{ __('At least 10 characters with letters and numbers.') }}</p>
                        </div>
                    </div>
                @endif
            </div>

            <div class="auth-actions">
                @if ($step > 1)
                    <button type="button" wire:key="reg-back" wire:click="back" class="btn btn-secondary btn-lg btn-icon !h-12 !w-12 auth-back"
                            aria-label="{{ __('Back') }}">{{ icon_svg('arrow-left', 'h-[18px] w-[18px]') }}</button>
                @endif
                <button type="submit" class="btn btn-primary btn-lg flex-1" wire:loading.attr="disabled" wire:target="submit,back,goTo">
                    @if ($step < 3)
                        <span wire:loading.remove wire:target="submit">{{ __('Continue') }}</span>
                        <span wire:loading wire:target="submit">{{ icon_svg('loader-circle', 'h-4 w-4 animate-spin') }}</span>
                    @else
                        <span wire:loading.remove wire:target="submit">{{ __('Create business') }}</span>
                        <span wire:loading wire:target="submit" class="inline-flex items-center gap-2">{{ icon_svg('loader-circle', 'h-4 w-4 animate-spin') }} {{ __('Setting up…') }}</span>
                    @endif
                </button>
            </div>
        </form>

        <p class="auth-foot">{{ __('Already have an account?') }} <a href="{{ route('login') }}" class="auth-link font-semibold">{{ __('Log in') }}</a></p>
    </div>
</x-auth.card>
