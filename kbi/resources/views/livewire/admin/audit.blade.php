<div>
    <x-page-header title="Audit log" subtitle="Administrative actions and security events. Append-only." />
    <div class="flex flex-wrap gap-2 mb-4">
        <div class="segmented" role="tablist">@foreach (['platform' => 'Platform', 'security' => 'Security'] as $k => $l)<button type="button" role="tab" wire:click="$set('scope', '{{ $k }}')" aria-selected="{{ $scope === $k ? 'true' : 'false' }}">{{ $l }}</button>@endforeach</div>
        <input type="search" wire:model.live.debounce.300ms="action" class="input max-w-xs" placeholder="Filter by action" aria-label="Filter by action">
    </div>
    <div class="card overflow-hidden">
        <div class="overflow-x-auto"><table class="table">
            <thead><tr><th>When</th><th>Action</th><th>Actor</th><th class="hidden md:table-cell">Business</th><th class="hidden lg:table-cell">Details</th><th class="hidden md:table-cell">IP</th></tr></thead>
            <tbody>
            @forelse ($logs as $l)
                <tr><td class="tabular-nums text-muted whitespace-nowrap">{{ local_time($l->created_at, 'd M Y H:i') }}</td><td class="font-medium">{{ $l->action }}</td>
                    <td class="text-muted">{{ $l->user?->email ?? '—' }}</td><td class="hidden md:table-cell text-muted">{{ $l->business?->name ?? '—' }}</td>
                    <td class="hidden lg:table-cell text-[12.5px] text-muted max-w-xs truncate">{{ $l->properties ? json_encode($l->properties, JSON_UNESCAPED_UNICODE) : '' }}</td>
                    <td class="hidden md:table-cell text-muted tabular-nums">{{ $l->ip_address }}</td></tr>
            @empty
                <tr><td colspan="6"><x-empty icon="shield" title="No events" /></td></tr>
            @endforelse
            </tbody>
        </table></div>
        <div class="px-4 py-3 border-t border-line">{{ $logs->links() }}</div>
    </div>
</div>
