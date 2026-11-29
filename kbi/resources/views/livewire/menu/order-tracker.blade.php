<div class="max-w-lg mx-auto px-4 py-8" @if ($tracking && $o->status->isOpen()) wire:poll.10s @endif>
    <div class="text-center">
        @if ($b->logoUrl())<img src="{{ $b->logoUrl() }}" alt="" class="h-14 w-14 rounded-2xl object-cover mx-auto mb-3">@endif
        <p class="text-[15px] text-muted">{{ $b->displayName() }}</p>
        <h1 class="mt-1 text-3xl font-bold tabular-nums">{{ __('Order') }} {{ $o->displayNumber() }}</h1>
        @if ($o->table)<p class="text-muted">{{ __('Table :t', ['t' => $o->table->name]) }}</p>@endif
    </div>

    @php
        $steps = ['new' => __('Received'), 'accepted' => __('Accepted'), 'preparing' => __('Preparing'), 'ready' => __('Ready'), 'completed' => __('Completed')];
        $rank = ['new' => 0, 'accepted' => 1, 'preparing' => 2, 'ready' => 3, 'served' => 3, 'completed' => 4];
        $current = $rank[$o->status->value] ?? -1;
    @endphp
    <section class="card card-pad mt-6" aria-live="polite">
        @if (in_array($o->status->value, ['rejected', 'cancelled'], true))
            <p class="text-center text-lg font-semibold text-negative">{{ $o->status->label() }}</p>
            <p class="text-center text-[15px] text-muted mt-1">{{ __('Please ask our staff for help.') }}</p>
        @elseif (! $tracking)
            <p class="text-center text-lg font-semibold">{{ __('Thank you! Your order was received.') }}</p>
        @else
            <ol class="space-y-4">
                @foreach ($steps as $key => $label)
                    @php($i = $loop->index)
                    <li class="flex items-center gap-3">
                        <span class="grid place-items-center h-7 w-7 rounded-full shrink-0 transition-colors duration-[var(--duration-slow)] {{ $i < $current ? 'bg-ink text-white' : ($i === $current ? 'bg-leaf text-ink' : 'bg-mist text-gray') }}">
                            @if ($i < $current){{ icon_svg('check', 'h-4 w-4') }}@elseif ($i === $current)<span class="h-2 w-2 rounded-full bg-ink animate-[pulse-soft_1.6s_ease-in-out_infinite]"></span>@endif
                        </span>
                        <span class="text-[15px] {{ $i <= $current ? 'font-semibold' : 'text-muted' }}">{{ $label }}</span>
                    </li>
                @endforeach
            </ol>
            @if ($o->status->isOpen())<p class="mt-5 text-[13px] text-muted text-center">{{ __('This page updates automatically.') }}</p>@endif
        @endif
    </section>

    <section class="card mt-4">
        <ul class="divide-hair">
            @foreach ($o->items as $it)
                <li class="px-5 py-3 flex gap-3 text-[15px]"><span class="font-semibold tabular-nums">{{ $it->quantity }}×</span>
                    <span class="flex-1">{{ $it->name() }}@if ($it->modifiers->isNotEmpty())<span class="block text-[13px] text-muted">{{ $it->modifiers->map(fn ($m) => $m->name())->implode(' · ') }}</span>@endif</span>
                    <span class="tabular-nums">{{ money($it->line_total_minor, $o->currency) }}</span></li>
            @endforeach
        </ul>
        <div class="px-5 py-4 border-t border-line flex justify-between font-bold text-lg"><span>{{ __('Total') }}</span><span class="tabular-nums">{{ money($o->total_minor, $o->currency) }}</span></div>
    </section>
    <p class="mt-4 text-center text-[13px] text-muted">{{ __('Payment: :s', ['s' => __('payment_status.'.$o->payment_status)]) }}</p>
    <div class="mt-6 text-center">
        @if ($o->dining_table_id && $o->table)
            <a href="{{ route('menu.table', [$b->slug, $o->table->qr_token]) }}" class="btn btn-secondary">{{ __('Order more') }}</a>
        @elseif ($o->channel === 'telegram')
            <a href="{{ route('telegram.shop', $b->slug) }}" class="btn btn-secondary">{{ __('Back to shop') }}</a>
        @else
            <a href="{{ route($o->channel === 'online' ? 'store.show' : 'menu.show', $b->slug) }}" class="btn btn-secondary">{{ __('Back to menu') }}</a>
        @endif
    </div>
</div>
