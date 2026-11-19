<div class="card overflow-hidden flex flex-col {{ $compact ? 'h-[460px]' : 'min-h-[520px]' }}">
    <div class="flex items-center justify-between px-5 py-3.5 border-b border-line">
        <div class="flex items-center gap-2.5">
            <x-ai-avatar :size="36" />
            <div><p class="text-[15px] font-semibold leading-tight">{{ __('KBI Assistant') }}</p><p class="text-[12px] text-muted">{{ __('Sample shop: Sokha Coffee & Num Pang') }}</p></div>
        </div>
        <span class="badge">{{ __('Sample data') }}</span>
    </div>
    <div class="flex-1 overflow-y-auto px-5 py-4 space-y-3 bg-mist/50" aria-live="polite" x-data x-init="$watch('$wire.messages', () => $nextTick(() => $el.scrollTop = $el.scrollHeight))">
        @if (! $messages)
            <p class="text-[15px] text-muted">{{ __('Ask a question about the sample shop — in Khmer or English.') }}</p>
            <div class="flex flex-wrap gap-2">
                @foreach (['តើថ្ងៃនេះហាងខ្ញុំលក់បានប៉ុន្មាន?', 'តើទំនិញណាខ្លះជិតអស់ស្តុក?', 'តើផលិតផលណាដែលលក់ដាច់ជាងគេ?', 'ជួយសង្ខេបលទ្ធផលអាជីវកម្មប្រចាំថ្ងៃ។', 'What stock should I reorder?', 'How much did I spend this month?'] as $s)
                    <button type="button" wire:click="$set('question', @js($s))" class="h-9 px-3.5 rounded-full bg-white text-sm ring-1 ring-inset ring-line hover:ring-ink transition-shadow" @if (preg_match('/\p{Khmer}/u', $s)) lang="km" @endif>{{ $s }}</button>
                @endforeach
            </div>
        @endif
        @foreach ($messages as $i => $m)
            <div class="flex {{ $m['role'] === 'user' ? 'justify-end' : 'justify-start' }} animate-[fade-up_var(--duration-base)_var(--ease-out)_both]" wire:key="dm-{{ $i }}">
                <div class="max-w-[85%] rounded-[18px] px-4 py-2.5 text-[15px] leading-relaxed whitespace-pre-line {{ $m['role'] === 'user' ? 'bg-ink text-white rounded-br-md' : 'bg-white rounded-bl-md' }}">{{ $m['content'] }}</div>
            </div>
        @endforeach
        <div wire:loading.flex wire:target="ask" class="justify-start">
            <div class="bg-white rounded-[18px] rounded-bl-md pl-2 pr-4 py-2 flex items-center gap-1.5" role="status" aria-label="{{ __('Thinking') }}">
                <x-ai-avatar :size="28" :thinking="true" class="mr-1" />
                <span class="h-2 w-2 rounded-full bg-gray animate-[pulse-soft_1s_ease-in-out_infinite]"></span>
                <span class="h-2 w-2 rounded-full bg-gray animate-[pulse-soft_1s_ease-in-out_0.2s_infinite]"></span>
                <span class="h-2 w-2 rounded-full bg-gray animate-[pulse-soft_1s_ease-in-out_0.4s_infinite]"></span>
            </div>
        </div>
    </div>
    <form wire:submit="ask" class="p-3 border-t border-line">
        <div class="flex gap-2">
            <label for="demo-q" class="sr-only">{{ __('Your question') }}</label>
            <input id="demo-q" wire:model="question" class="input" placeholder="{{ __('Ask about sales, stock or debts…') }}" maxlength="300" autocomplete="off" @disabled(! $enabled)>
            <button class="btn btn-primary btn-icon shrink-0" aria-label="{{ __('Send') }}" wire:loading.attr="disabled" @disabled(! $enabled)>{{ icon_svg('send', 'h-4 w-4') }}</button>
            @if ($messages)<button type="button" wire:click="resetChat" class="btn btn-ghost btn-icon shrink-0" aria-label="{{ __('Start over') }}">{{ icon_svg('rotate-ccw', 'h-4 w-4') }}</button>@endif
        </div>
        @error('question')<p class="error px-1">{{ $message }}</p>@enderror
        <p class="mt-2 px-1 text-[12px] text-muted">{{ __('Demonstration only — answers use a fixed sample dataset, not real business data.') }}</p>
    </form>
</div>
