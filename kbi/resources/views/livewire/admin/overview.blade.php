<div>
    <x-page-header title="Platform overview" :subtitle="local_time(now(), 'l, j F Y H:i')" />
    <div class="grid grid-cols-2 lg:grid-cols-4 gap-3">
        <x-stat label="Businesses" :value="number_format($businesses['total'])" :hint="$businesses['active'].' active · '.$businesses['suspended'].' suspended'" :href="route('admin.businesses')" />
        <x-stat label="New registrations (7 days)" :value="$businesses['new7']" :hint="$businesses['new30'].' in the last 30 days'" />
        <x-stat label="Subscription revenue (month)" :value="money($revenue['month'], 'USD')" :hint="money($revenue['all'], 'USD').' all time · '.money($revenue['pending'], 'USD').' pending'" />
        <x-stat label="Platform orders (30 days)" :value="number_format($orders30)" :hint="collect($ordersByChannel)->map(fn ($c, $k) => strtoupper($k).' '.$c)->implode(' · ') ?: '—'" />
    </div>
    <div class="mt-4 grid lg:grid-cols-3 gap-4 items-start">
        <section class="card card-pad">
            <h2 class="section-title">System health</h2>
            <ul class="mt-3 divide-hair text-[15px]">
                @foreach ($health as [$name, $ok, $detail])
                    <li class="flex items-center gap-3 py-2.5"><span class="dot {{ $ok ? 'bg-positive' : 'bg-caution' }}"></span><span class="flex-1">{{ $name }}</span><span class="text-[13px] text-muted text-right">{{ $detail }}</span></li>
                @endforeach
            </ul>
        </section>
        <section class="card card-pad">
            <h2 class="section-title">Subscriptions</h2>
            @forelse ($subs as $s)
                <div class="flex justify-between py-2.5 text-[15px] {{ $loop->first ? 'mt-2' : 'border-t border-line' }}"><span>{{ $s->plan }} <span class="text-muted">· {{ $s->status }}</span></span><span class="tabular-nums font-medium">{{ $s->c }}</span></div>
            @empty
                <p class="mt-2 text-muted">No subscriptions yet.</p>
            @endforelse
            <h3 class="text-sm font-semibold mt-5">AI usage this month</h3>
            @forelse ($ai as $a)
                <div class="flex justify-between py-2 text-sm"><span>{{ $a->scope }} · {{ $a->status }}</span><span class="tabular-nums">{{ $a->c }} req · {{ number_format((int) $a->t) }} tok</span></div>
            @empty
                <p class="mt-2 text-sm text-muted">No AI requests yet.</p>
            @endforelse
        </section>
        <section class="card card-pad">
            <h2 class="section-title">Inbox</h2>
            <a href="{{ route('admin.inbox') }}" wire:navigate class="mt-3 flex justify-between py-2.5 text-[15px]"><span>New inquiries</span><span class="badge {{ $inbox['inquiries'] ? 'badge-dark' : '' }}">{{ $inbox['inquiries'] }}</span></a>
            <a href="{{ route('admin.inbox', ['tab' => 'support']) }}" wire:navigate class="flex justify-between py-2.5 text-[15px] border-t border-line"><span>Open support requests</span><span class="badge {{ $inbox['support'] ? 'badge-dark' : '' }}">{{ $inbox['support'] }}</span></a>
            <p class="mt-4 text-[13px] text-muted">{{ number_format($users) }} user accounts in total.</p>
        </section>
    </div>
    <section class="card mt-4 overflow-hidden">
        <h2 class="section-title px-5 pt-5">Latest businesses</h2>
        <div class="overflow-x-auto"><table class="table mt-2"><thead><tr><th>Business</th><th>Type</th><th class="hidden sm:table-cell">Owner</th><th>Status</th><th class="text-right">Registered</th></tr></thead>
            <tbody>@foreach ($recent as $b)<tr><td><a href="{{ route('admin.businesses.show', $b->id) }}" wire:navigate class="font-medium hover:underline">{{ $b->name }}</a></td><td class="text-muted">{{ $b->type?->name_en }}</td>
                <td class="hidden sm:table-cell text-muted">{{ $b->owner?->email }}</td><td><span class="badge {{ $b->status === 'active' ? 'badge-positive' : 'badge-negative' }}">{{ $b->status }}</span></td><td class="text-right text-muted tabular-nums">{{ local_time($b->created_at, 'd M Y') }}</td></tr>@endforeach</tbody></table></div>
    </section>
</div>
