<div>
    <a href="{{ route('admin.businesses') }}" wire:navigate class="inline-flex items-center gap-1 text-sm font-medium text-muted hover:text-ink mb-3">{{ icon_svg('arrow-left', 'h-4 w-4') }} Businesses</a>
    <x-page-header :title="$b->name" :subtitle="$b->type?->name_en.' · /'.$b->slug.' · registered '.local_time($b->created_at, 'd M Y')">
        <x-slot:actions><span class="badge {{ $b->status === 'active' ? 'badge-positive' : 'badge-negative' }}">{{ $b->status }}</span></x-slot:actions>
    </x-page-header>

    <div class="grid lg:grid-cols-3 gap-4 items-start">
        <div class="lg:col-span-2 space-y-4">
            <section class="card card-pad">
                <h2 class="section-title">Profile</h2>
                <dl class="mt-3 grid sm:grid-cols-2 gap-x-6 gap-y-2 text-[15px]">
                    <div><dt class="text-[13px] text-muted">Owner</dt><dd>{{ $b->owner?->name }} · {{ $b->owner?->email }}</dd></div>
                    <div><dt class="text-[13px] text-muted">Phone</dt><dd>{{ $b->phone ?: '—' }}</dd></div>
                    <div><dt class="text-[13px] text-muted">Address</dt><dd>{{ $b->address ?: '—' }}</dd></div>
                    <div><dt class="text-[13px] text-muted">Currency</dt><dd>{{ $b->base_currency }}</dd></div>
                    <div><dt class="text-[13px] text-muted">Branches</dt><dd>{{ $b->branches->count() }}</dd></div>
                    <div><dt class="text-[13px] text-muted">Menu</dt><dd>{{ $b->menu_published ? 'Published' : 'Not published' }}</dd></div>
                </dl>
                <div class="mt-4 grid grid-cols-4 gap-2 text-center">
                    @foreach ($counts as $k => $v)<div class="rounded-[var(--radius-md)] bg-mist py-3"><p class="font-semibold tabular-nums">{{ number_format($v) }}</p><p class="text-[12.5px] text-muted">{{ $k }}</p></div>@endforeach
                </div>
                @if ($b->suspended_reason)<p class="mt-4 text-[15px] text-negative">Suspended: {{ $b->suspended_reason }}</p>@endif
            </section>

            <section class="card overflow-hidden">
                <h2 class="section-title px-5 pt-5">Team</h2>
                <ul class="mt-2 divide-hair">@foreach ($members as $m)<li class="px-5 py-2.5 flex justify-between text-[15px]"><span>{{ $m->user->name }} <span class="text-muted">· {{ $m->user->email }}</span></span><span class="badge">{{ $m->role }}{{ $m->status !== 'active' ? ' · '.$m->status : '' }}</span></li>@endforeach</ul>
            </section>

            <section class="card card-pad">
                <h2 class="section-title">Financial summary</h2>
                @if ($finance)
                    <p class="text-[13px] text-muted mt-1">Last 30 days · viewed under owner-granted support access (logged)</p>
                    <dl class="mt-3 grid grid-cols-2 gap-2 text-[15px]">
                        @foreach (['revenue' => 'Revenue', 'expenses' => 'Expenses', 'gross_profit' => 'Gross profit (est.)', 'net_profit' => 'Net profit (est.)', 'orders' => 'Orders'] as $k => $l)
                            <div class="rounded-[var(--radius-md)] bg-mist p-3"><dt class="text-[13px] text-muted">{{ $l }}</dt><dd class="font-semibold tabular-nums">{{ $k === 'orders' ? $finance[$k] : money($finance[$k], $b->base_currency) }}</dd></div>
                        @endforeach
                    </dl>
                @elseif ($b->supportAccessActive())
                    <p class="mt-2 text-[15px] text-muted">The owner granted support access until {{ local_time($b->support_access_until) }}. Opening the summary is recorded in the audit log.</p>
                    <button wire:click="openFinance" class="btn btn-secondary mt-3">Open read-only summary</button>
                @else
                    <p class="mt-2 text-[15px] text-muted">Not available. Merchant financial records are private; the owner can grant time-limited support access from their Settings.</p>
                @endif
            </section>

            <section class="card overflow-hidden">
                <h2 class="section-title px-5 pt-5">Administrative history</h2>
                <ul class="mt-2 divide-hair">
                    @forelse ($audit as $a)<li class="px-5 py-2.5 text-sm flex justify-between gap-4"><span>{{ $a->action }} <span class="text-muted">· {{ $a->user?->email }}</span></span><span class="text-muted tabular-nums">{{ local_time($a->created_at, 'd M H:i') }}</span></li>
                    @empty<li class="px-5 py-4 text-sm text-muted">No administrative actions yet.</li>@endforelse
                </ul>
            </section>
        </div>

        <div class="space-y-4">
            <section class="card card-pad space-y-3">
                <h2 class="section-title">Status</h2>
                @if ($b->status === 'active')
                    <x-field label="Reason for suspension" for="rs" error="reason"><input id="rs" wire:model="reason" class="input"></x-field>
                    <button wire:click="suspend" wire:confirm="Suspend this business? Its team will lose access immediately." class="btn btn-danger w-full">Suspend business</button>
                @else
                    <button wire:click="activate" class="btn btn-primary w-full">Reactivate business</button>
                @endif
            </section>
            <section class="card card-pad space-y-3">
                <h2 class="section-title">Subscription</h2>
                @foreach ($subs->take(3) as $s)
                    <p class="text-[15px] {{ $loop->first ? 'font-medium' : 'text-muted text-sm' }}">{{ $s->plan->name_en }} · {{ $s->status }}
                        @if ($s->trial_ends_at)<span class="block text-[13px] text-muted">trial ends {{ local_time($s->trial_ends_at, 'd M Y') }}</span>@endif
                        @if ($s->current_period_end)<span class="block text-[13px] text-muted">period ends {{ local_time($s->current_period_end, 'd M Y') }}</span>@endif</p>
                @endforeach
                <form wire:submit="assignPlan" class="space-y-3 pt-3 border-t border-line">
                    <select wire:model="planId" class="input" aria-label="Plan"><option value="">Choose plan…</option>@foreach ($plans as $p)<option value="{{ $p->id }}">{{ $p->name_en }} — {{ money($p->price_minor, $p->currency) }}</option>@endforeach</select>
                    @error('planId')<p class="error">{{ $message }}</p>@enderror
                    <div class="grid grid-cols-2 gap-2">
                        <select wire:model="planStatus" class="input" aria-label="Status"><option value="active">Active</option><option value="trialing">Trial</option><option value="past_due">Awaiting payment</option></select>
                        <input wire:model="months" type="number" min="1" class="input" aria-label="Months">
                    </div>
                    <button class="btn btn-primary w-full">Assign plan</button>
                </form>
            </section>
            <section class="card overflow-hidden">
                <h2 class="section-title px-5 pt-5">Invoices</h2>
                <ul class="mt-2 divide-hair">
                    @forelse ($invoices as $inv)
                        <li class="px-5 py-2.5 text-sm flex items-center justify-between gap-2"><span>{{ $inv->plan->name_en }} · {{ $inv->period_start->format('d M') }}–{{ $inv->period_end->format('d M Y') }}<span class="block text-muted">{{ money($inv->amount_minor, $inv->currency) }} · {{ $inv->status }}{{ $inv->payment_reference ? ' · '.$inv->payment_reference : '' }}</span></span>
                            @if ($inv->status === 'pending')<button wire:click="$set('payInvoice', {{ $inv->id }})" class="btn btn-secondary btn-sm">Mark paid</button>@endif</li>
                    @empty
                        <li class="px-5 py-4 text-sm text-muted">No invoices.</li>
                    @endforelse
                </ul>
            </section>
        </div>
    </div>

    <x-modal wire:model="payInvoice" title="Record subscription payment">
        <form wire:submit="markPaid" class="space-y-4">
            <x-field label="Payment reference" for="pr" error="payRef" hint="Bank or KHQR transaction ID you verified."><input id="pr" wire:model="payRef" class="input"></x-field>
            <div class="flex justify-end gap-2"><button type="button" class="btn btn-secondary" wire:click="$set('payInvoice', null)">Cancel</button><button class="btn btn-primary">Mark as paid</button></div>
        </form>
    </x-modal>
</div>
