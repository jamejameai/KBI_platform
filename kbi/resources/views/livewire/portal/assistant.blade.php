<div class="max-w-3xl mx-auto flex flex-col min-h-[calc(100vh-8rem)]">
    <x-page-header :title="__('Assistant')" :subtitle="__('Ask about your sales, stock, debts and profit. Answers use only your recorded data.')">
        <x-slot:actions>
            @if ($quotaLeft !== null)<span class="badge">{{ trans_choice(':n question left this month|:n questions left this month', $quotaLeft, ['n' => $quotaLeft]) }}</span>@endif
            @if ($messages->isNotEmpty())<button wire:click="newChat" class="btn btn-secondary btn-sm">{{ __('New chat') }}</button>@endif
        </x-slot:actions>
    </x-page-header>

    @unless ($providerReady)
        <p class="mb-4 text-[13px] text-muted flex items-center gap-2"><span class="dot bg-gray"></span>{{ __('AI provider not connected — answers come from KBI’s built-in analysis of your records.') }}</p>
    @endunless

    <div class="flex-1 space-y-4" aria-live="polite">
        @if ($messages->isEmpty())
            <div class="card card-pad text-center">
                <x-ai-avatar :size="56" class="mb-3 inline-block" />
                <p class="section-title">{{ __('What would you like to know?') }}</p>
                <div class="mt-4 flex flex-wrap justify-center gap-2">
                    @foreach ([__('Summarize today’s business performance'), __('Which products made the most profit this month?'), __('How much did I spend this week?'), __('What stock should I reorder?'), 'តើថ្ងៃនេះហាងខ្ញុំលក់បានប៉ុន្មាន?', 'តើអតិថិជនណាខ្លះជំពាក់?'] as $s)
                        <button type="button" wire:click="$set('question', @js($s))" class="h-9 px-4 rounded-full bg-mist text-sm hover:bg-sage transition-colors">{{ $s }}</button>
                    @endforeach
                </div>
            </div>
        @endif
        @foreach ($messages as $m)
            <div class="flex {{ $m->role === 'user' ? 'justify-end' : 'justify-start' }} animate-[fade-up_var(--duration-base)_var(--ease-out)_both]" wire:key="am-{{ $m->id }}">
                <div class="max-w-[85%] rounded-[18px] px-4 py-3 text-[15px] leading-relaxed whitespace-pre-line {{ $m->role === 'user' ? 'bg-ink text-white rounded-br-md' : 'bg-white rounded-bl-md' }}">{{ $m->content }}
                    @if ($m->role === 'assistant' && ($m->meta['source'] ?? '') === 'offline')<span class="block mt-2 text-[12px] text-muted">{{ __('Built-in analysis') }}</span>@endif
                </div>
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

    <form wire:submit="ask" class="sticky bottom-4 mt-6">
        <div class="pop p-2 flex items-end gap-2">
            <label for="q" class="sr-only">{{ __('Your question') }}</label>
            <textarea id="q" wire:model="question" rows="1" class="flex-1 resize-none bg-transparent px-3 py-2.5 text-[15px] focus:outline-none" placeholder="{{ __('Ask in Khmer or English…') }}"
                      @keydown.enter.prevent="if (!$event.shiftKey) $wire.ask()" @disabled(! $enabled)></textarea>
            <button class="btn btn-primary btn-icon" aria-label="{{ __('Send') }}" wire:loading.attr="disabled" @disabled(! $enabled)>{{ icon_svg('send', 'h-4 w-4') }}</button>
        </div>
        @error('question')<p class="error px-2">{{ $message }}</p>@enderror
        <p class="mt-2 px-2 text-[12px] text-muted">{{ __('The assistant cannot change your data or take payments. Profit figures are estimates.') }}</p>
    </form>
</div>
