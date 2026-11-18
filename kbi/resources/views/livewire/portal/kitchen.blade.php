<div wire:poll.10s
     x-data="{
        known: @js($ids),
        online: navigator.onLine,
        flash: false,
        init() {
            window.addEventListener('online', () => { this.online = true; $wire.$refresh() });
            window.addEventListener('offline', () => this.online = false);
            window.kbiRealtime?.().then(echo => echo?.private(@js($channel))
                .listen('.order.placed', () => $wire.$refresh())
                .listen('.order.status', () => $wire.$refresh()));
            Livewire.hook('morphed', () => this.check());
        },
        check() {
            const now = JSON.parse(this.$el.dataset.ids || '[]');
            const fresh = now.filter(id => !this.known.includes(id));
            if (fresh.length) { this.flash = true; $store.chime.play(); setTimeout(() => this.flash = false, 2400); }
            this.known = now;
        },
        age(ts) { const m = Math.floor((Date.now() / 1000 - ts) / 60); return m < 1 ? '<1m' : m + 'm'; },
        tick: 0,
     }"
     x-init="setInterval(() => tick++, 30000)"
     data-ids='@json($ids)'>
    <x-page-header :title="__('Kitchen')" :subtitle="__('Live order queue · updates automatically')">
        <x-slot:actions>
            <span class="badge" :class="online ? '' : 'badge-negative'">
                <span class="dot" :class="online ? 'bg-positive' : 'bg-negative'"></span>
                <span x-text="online ? @js(__('Connected')) : @js(__('Offline — reconnecting'))"></span>
            </span>
            <button type="button" class="btn btn-secondary btn-sm" x-show="!$store.chime.enabled" @click="$store.chime.enable()">{{ icon_svg('volume-2', 'h-4 w-4') }} {{ __('Enable sound') }}</button>
        </x-slot:actions>
    </x-page-header>

    <div x-show="flash" x-cloak x-transition.opacity class="mb-4 card px-4 py-3 bg-ink text-white flex items-center gap-3" role="alert">
        {{ icon_svg('bell', 'h-5 w-5') }} <span class="font-semibold">{{ __('New order received') }}</span>
    </div>

    <div class="grid md:grid-cols-3 gap-4 items-start">
        @foreach (['new' => __('New'), 'preparing' => __('Preparing'), 'ready' => __('Ready')] as $key => $label)
            <section aria-labelledby="col-{{ $key }}">
                <h2 id="col-{{ $key }}" class="flex items-center gap-2 px-1 mb-3 text-[15px] font-semibold">
                    {{ $label }} <span class="badge">{{ $columns[$key]->count() }}</span>
                </h2>
                <div class="space-y-3">
                    @forelse ($columns[$key] as $o)
                        <article wire:key="k-{{ $o->id }}-{{ $o->status->value }}" class="card p-4 animate-[fade-up_var(--duration-base)_var(--ease-out)_both] {{ $key === 'new' ? 'ring-2 ring-ink' : '' }}">
                            <header class="flex items-start justify-between gap-3">
                                <div>
                                    <p class="text-2xl font-bold tabular-nums leading-none">{{ $o->displayNumber() }}</p>
                                    <p class="mt-1.5 text-[15px] font-medium">
                                        {{ $o->table ? __('Table :t', ['t' => $o->table->name]) : __('fulfillment.'.$o->fulfillment) }}
                                        <span class="text-muted">· {{ __('order_channel.'.$o->channel) }}</span>
                                    </p>
                                </div>
                                <span class="badge tabular-nums" x-text="(tick, age({{ $o->created_at->timestamp }}))" title="{{ __('Waiting time') }}"></span>
                            </header>
                            <ul class="mt-3 space-y-2">
                                @foreach ($o->items as $it)
                                    <li class="text-[17px] leading-snug">
                                        <span class="font-bold tabular-nums">{{ $it->quantity }}×</span> {{ $it->name() }}
                                        @if ($it->variant_name)<span class="text-muted">({{ $it->variant_name }})</span>@endif
                                        @if ($it->modifiers->isNotEmpty())
                                            <span class="block text-[14px] text-muted pl-7">{{ $it->modifiers->map(fn ($m) => $m->name())->implode(' · ') }}</span>
                                        @endif
                                        @if ($it->note)<span class="block text-[14px] font-medium pl-7">“{{ $it->note }}”</span>@endif
                                    </li>
                                @endforeach
                            </ul>
                            @if ($o->note)<p class="mt-3 text-[14px] rounded-lg bg-mist px-3 py-2"><span class="font-semibold">{{ __('Note') }}:</span> {{ $o->note }}</p>@endif
                            <footer class="mt-4 grid grid-cols-2 gap-2">
                                @switch($o->status)
                                    @case(\App\Enums\OrderStatus::New)
                                        @if ($canManage)<button wire:click="move({{ $o->id }}, 'rejected')" wire:confirm="{{ __('Reject this order?') }}" class="btn btn-danger btn-lg">{{ __('Reject') }}</button>@endif
                                        <button wire:click="move({{ $o->id }}, 'accepted')" class="btn btn-primary btn-lg {{ $canManage ? '' : 'col-span-2' }}">{{ __('Accept') }}</button>
                                        @break
                                    @case(\App\Enums\OrderStatus::Accepted)
                                        <button wire:click="move({{ $o->id }}, 'preparing')" class="btn btn-secondary btn-lg">{{ __('Start') }}</button>
                                        <button wire:click="move({{ $o->id }}, 'ready')" class="btn btn-primary btn-lg">{{ __('Ready') }}</button>
                                        @break
                                    @case(\App\Enums\OrderStatus::Preparing)
                                        <button wire:click="move({{ $o->id }}, 'ready')" class="btn btn-primary btn-lg col-span-2">{{ __('Mark ready') }}</button>
                                        @break
                                    @case(\App\Enums\OrderStatus::Ready)
                                        <button wire:click="move({{ $o->id }}, 'served')" class="btn btn-secondary btn-lg {{ $canManage ? '' : 'col-span-2' }}">{{ __('Served') }}</button>
                                        @if ($canManage)<button wire:click="move({{ $o->id }}, 'completed')" class="btn btn-primary btn-lg">{{ __('Complete') }}</button>@endif
                                        @break
                                @endswitch
                            </footer>
                        </article>
                    @empty
                        <div class="rounded-[var(--radius-card)] border border-dashed border-line py-10 text-center text-[15px] text-muted">{{ __('Nothing here') }}</div>
                    @endforelse
                </div>
            </section>
        @endforeach
    </div>
</div>
