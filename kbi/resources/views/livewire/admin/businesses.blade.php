<div>
    <x-page-header title="Businesses" subtitle="Registered workspaces. Merchant financial data is not shown here." />
    <div class="flex flex-wrap gap-2 mb-4">
        <input type="search" wire:model.live.debounce.300ms="search" class="input max-w-sm" placeholder="Name, slug, phone or owner email" aria-label="Search">
        <select wire:model.live="status" class="input w-auto" aria-label="Status"><option value="">All statuses</option><option value="active">Active</option><option value="suspended">Suspended</option></select>
        <select wire:model.live="type" class="input w-auto" aria-label="Type"><option value="">All types</option>@foreach ($types as $t)<option value="{{ $t->id }}">{{ $t->name_en }}</option>@endforeach</select>
    </div>
    <div class="card overflow-hidden">
        <div class="overflow-x-auto"><table class="table">
            <thead><tr><th>Business</th><th>Type</th><th class="hidden md:table-cell">Owner</th><th>Plan</th><th class="text-right">Team</th><th>Status</th><th class="hidden lg:table-cell text-right">Registered</th></tr></thead>
            <tbody>
            @forelse ($businesses as $b)
                <tr>
                    <td><a href="{{ route('admin.businesses.show', $b->id) }}" wire:navigate class="font-medium hover:underline">{{ $b->name }}</a><span class="block text-[12.5px] text-muted">/{{ $b->slug }}@if ($b->is_demo) · demo @endif</span></td>
                    <td class="text-muted">{{ $b->type?->name_en }}</td>
                    <td class="hidden md:table-cell text-muted">{{ $b->owner?->email }}</td>
                    <td>{{ $b->subscription?->plan?->name_en ?? '—' }} <span class="text-[12.5px] text-muted">{{ $b->subscription?->status }}</span></td>
                    <td class="text-right tabular-nums">{{ $b->memberships_count }}</td>
                    <td><span class="badge {{ $b->status === 'active' ? 'badge-positive' : 'badge-negative' }}">{{ $b->status }}</span></td>
                    <td class="hidden lg:table-cell text-right text-muted tabular-nums">{{ local_time($b->created_at, 'd M Y') }}</td>
                </tr>
            @empty
                <tr><td colspan="7"><x-empty icon="building-2" title="No businesses found" /></td></tr>
            @endforelse
            </tbody>
        </table></div>
        <div class="px-4 py-3 border-t border-line">{{ $businesses->links() }}</div>
    </div>
</div>
