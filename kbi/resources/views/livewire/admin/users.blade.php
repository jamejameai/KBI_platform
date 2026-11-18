<div>
    <x-page-header title="Users" subtitle="Platform administrators, business owners and staff accounts." />
    <div class="flex flex-wrap gap-2 mb-4">
        <input type="search" wire:model.live.debounce.300ms="search" class="input max-w-sm" placeholder="Name or email" aria-label="Search">
        <div class="segmented" role="tablist">@foreach (['' => 'All', 'owners' => 'Owners', 'staff' => 'Staff', 'admins' => 'Admins'] as $k => $l)<button type="button" role="tab" wire:click="$set('kind', '{{ $k }}')" aria-selected="{{ $kind === $k ? 'true' : 'false' }}">{{ $l }}</button>@endforeach</div>
    </div>
    <div class="card overflow-hidden">
        <div class="overflow-x-auto"><table class="table">
            <thead><tr><th>User</th><th class="text-right">Businesses</th><th>Role</th><th>Status</th><th class="hidden md:table-cell">Last login</th><th></th></tr></thead>
            <tbody>
            @foreach ($users as $u)
                <tr wire:key="u-{{ $u->id }}">
                    <td><p class="font-medium">{{ $u->name }}</p><p class="text-[12.5px] text-muted">{{ $u->email }}</p></td>
                    <td class="text-right tabular-nums">{{ $u->memberships_count }}</td>
                    <td>@if ($u->is_platform_admin)<span class="badge badge-dark">{{ $u->platform_role }}</span>@else<span class="text-muted">—</span>@endif</td>
                    <td><span class="badge {{ $u->status === 'active' ? 'badge-positive' : 'badge-negative' }}">{{ $u->status }}</span></td>
                    <td class="hidden md:table-cell text-muted tabular-nums">{{ $u->last_login_at ? local_time($u->last_login_at, 'd M Y H:i') : 'Never' }}</td>
                    <td class="text-right whitespace-nowrap">
                        <button wire:click="$set('historyFor', {{ $u->id }})" class="btn btn-ghost btn-sm">History</button>
                        @if ($u->id !== auth()->id())
                            <button wire:click="toggleStatus({{ $u->id }})" wire:confirm="{{ $u->status === 'active' ? 'Suspend this account? They will be signed out.' : 'Reactivate this account?' }}" class="btn btn-ghost btn-sm">{{ $u->status === 'active' ? 'Suspend' : 'Activate' }}</button>
                            @if (auth()->user()->platform_role === 'super_admin')
                                <select class="input !h-8 !w-auto text-sm inline-block" aria-label="Platform role" wire:change="setAdmin({{ $u->id }}, $event.target.value)">
                                    <option value="none" @selected(! $u->is_platform_admin)>No admin</option><option value="support" @selected($u->platform_role === 'support')>Support</option><option value="super_admin" @selected($u->platform_role === 'super_admin')>Super admin</option>
                                </select>
                            @endif
                        @endif
                    </td>
                </tr>
            @endforeach
            </tbody>
        </table></div>
        <div class="px-4 py-3 border-t border-line">{{ $users->links() }}</div>
    </div>
    <x-modal wire:model="historyFor" title="Access history">
        <ul class="divide-hair text-sm">
            @forelse ($history as $h)<li class="py-2 flex justify-between gap-4"><span>{{ $h->action }}</span><span class="text-muted tabular-nums">{{ local_time($h->created_at, 'd M H:i') }} · {{ $h->ip_address }}</span></li>
            @empty<li class="py-3 text-muted">No security events recorded.</li>@endforelse
        </ul>
    </x-modal>
</div>
