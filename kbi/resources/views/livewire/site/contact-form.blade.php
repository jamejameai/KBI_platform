<div>
    @if ($sent)
        <div class="card card-pad text-center">
            <span class="inline-grid place-items-center h-12 w-12 rounded-full bg-sage mb-3">{{ icon_svg('check', 'h-5 w-5') }}</span>
            <p class="section-title">{{ __('Thank you — we received your message.') }}</p>
            <p class="mt-1 text-muted">{{ __('Our team will contact you within one business day.') }}</p>
        </div>
    @else
        <form wire:submit="send" class="card card-pad space-y-4" novalidate>
            <div class="grid sm:grid-cols-2 gap-4">
                <x-field :label="__('Your name')" for="c-name" error="name"><input id="c-name" wire:model="name" class="input" autocomplete="name"></x-field>
                <x-field :label="__('Business name')" for="c-biz" error="business_name"><input id="c-biz" wire:model="business_name" class="input" autocomplete="organization"></x-field>
                <x-field :label="__('Email')" for="c-email" error="email"><input id="c-email" type="email" wire:model="email" class="input" autocomplete="email"></x-field>
                <x-field :label="__('Phone or Telegram')" for="c-phone" error="phone"><input id="c-phone" type="tel" wire:model="phone" class="input" autocomplete="tel"></x-field>
            </div>
            <x-field :label="__('How can we help?')" for="c-msg" error="message"><textarea id="c-msg" wire:model="message" class="input" rows="5"></textarea></x-field>
            <div class="hidden" aria-hidden="true"><label>Website <input wire:model="website" tabindex="-1" autocomplete="off"></label></div>
            <button class="btn btn-primary btn-lg w-full sm:w-auto" wire:loading.attr="disabled">{{ __('Send message') }}</button>
        </form>
    @endif
</div>
