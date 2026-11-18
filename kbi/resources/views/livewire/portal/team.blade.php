<div>
    <x-page-header :title="__('Team')" :subtitle="__('Invite staff, choose what each person can do, and see their activity.')">
        <x-slot:actions><button wire:click="$set('showInvite', true)" class="btn btn-primary">{{ icon_svg('plus', 'h-4 w-4') }} {{ __('Invite') }}</button></x-slot:actions>
    </x-page-header>

    <div class="segmented mb-5" role="tablist">
        <button type="button" role="tab" wire:click="$set('tab', 'members')" aria-selected="{{ $tab === 'members' ? 'true' : 'false' }}">{{ __('Members') }}</button>
        <button type="button" role="tab" wire:click="$set('tab', 'activity')" aria-selected="{{ $tab === 'activity' ? 'true' : 'false' }}">{{ __('Activity') }}</button>
    </div>

    @if ($tab === 'members')
        <div class="card overflow-hidden">
            <ul class="divide-hair">
                @foreach ($members as $m)
                    <li class="px-5 py-4 flex flex-wrap items-center gap-4 {{ $m->status !== 'active' ? 'opacity-50' : '' }}" wire:key="m-{{ $m->id }}">
                        <span class="grid place-items-center h-10 w-10 rounded-full bg-mist font-semibold text-muted">{{ mb_strtoupper(mb_substr($m->user->name, 0, 1)) }}</span>
                        <div class="flex-1 min-w-[160px]">
                            <p class="font-medium">{{ $m->user->name }} @if ($m->user_id === auth()->id())<span class="text-muted font-normal">({{ __('you') }})</span>@endif</p>
                            <p class="text-[13px] text-muted">{{ $m->user->email }} · {{ $m->branches->isEmpty() ? __('All branches') : $m->branches->pluck('name')->implode(', ') }}</p>
                        </div>
                        <span class="badge {{ $m->role === 'owner' ? 'badge-dark' : '' }}">{{ __(ucfirst($m->role)) }}</span>
                        @if ($m->status !== 'active')<span class="badge badge-negative">{{ __('Removed') }}</span>
                        @elseif ($m->role !== 'owner')
                            <div class="flex gap-1">
                                <button wire:click="startEdit({{ $m->id }})" class="btn btn-secondary btn-sm">{{ __('Edit') }}</button>
                                <button wire:click="revoke({{ $m->id }})" wire:confirm="{{ __('Remove :n’s access? Their past activity is kept.', ['n' => $m->user->name]) }}" class="btn btn-ghost btn-sm text-negative">{{ __('Remove') }}</button>
                            </div>
                        @endif
                    </li>
                @endforeach
            </ul>
        </div>
        @if ($invites->isNotEmpty())
            <h2 class="section-title mt-6 mb-3">{{ __('Pending invitations') }}</h2>
            <div class="card overflow-hidden"><ul class="divide-hair">
                @foreach ($invites as $inv)
                    <li class="px-5 py-3 flex items-center gap-4"><span class="flex-1">{{ $inv->email }} <span class="text-[13px] text-muted">· {{ __(ucfirst($inv->role)) }} · {{ __('expires :d', ['d' => local_time($inv->expires_at, 'd M')]) }}</span></span>
                        <button wire:click="revokeInvite({{ $inv->id }})" class="btn btn-ghost btn-sm">{{ __('Revoke') }}</button></li>
                @endforeach
            </ul></div>
        @endif
    @else
        <div class="card overflow-hidden">
            @if ($activity->isEmpty())
                <x-empty icon="activity" :title="__('No activity yet')" />
            @else
                <ul class="divide-hair">
                    @foreach ($activity as $a)
                        <li class="px-5 py-3 flex gap-4 text-[15px]"><span class="text-muted tabular-nums w-32 shrink-0">{{ local_time($a->created_at, 'd M, H:i') }}</span>
                            <span class="flex-1"><span class="font-medium">{{ $a->user?->name ?? __('System') }}</span> <span class="text-muted">· {{ \Illuminate\Support\Str::headline(str_replace('.', ' ', $a->action)) }}</span></span></li>
                    @endforeach
                </ul>
            @endif
        </div>
    @endif

    <x-modal wire:model="showInvite" :title="__('Invite a team member')">
        @if ($inviteLink)
            <div class="space-y-3" x-data="{ copied: false }">
                <p class="text-[15px]">{{ __('We emailed the invitation. You can also send this link directly (valid for 7 days, works once):') }}</p>
                <p class="rounded-[var(--radius-md)] bg-mist p-3 text-sm break-all">{{ $inviteLink }}</p>
                <div class="flex gap-2"><button type="button" class="btn btn-secondary" @click="navigator.clipboard.writeText(@js($inviteLink)); copied = true" x-text="copied ? @js(__('Copied')) : @js(__('Copy link'))"></button>
                    <button type="button" class="btn btn-primary" wire:click="$set('inviteLink', null)">{{ __('Invite another') }}</button></div>
            </div>
        @else
            <form wire:submit="sendInvite" class="space-y-4">
                <x-field :label="__('Email')" for="ie" error="invite.email"><input id="ie" type="email" wire:model="invite.email" class="input"></x-field>
                <x-field :label="__('Role')" for="ir" error="invite.role">
                    <select id="ir" wire:model="invite.role" class="input">
                        @foreach (config('kbi.assignable_roles') as $r)<option value="{{ $r }}">{{ __(ucfirst($r)) }} — {{ __('role_help.'.$r) }}</option>@endforeach
                    </select>
                </x-field>
                @if ($branches->count() > 1)
                    <fieldset><legend class="label">{{ __('Branches') }} <span class="font-normal text-muted">({{ __('none selected = all') }})</span></legend>
                        <div class="flex flex-wrap gap-2">@foreach ($branches as $br)<label class="inline-flex items-center gap-2 text-[15px]"><input type="checkbox" value="{{ $br->id }}" wire:model="invite.branches" class="checkbox"> {{ $br->name }}</label>@endforeach</div></fieldset>
                @endif
                <div class="flex justify-end gap-2"><button type="button" class="btn btn-secondary" wire:click="$set('showInvite', false)">{{ __('Cancel') }}</button><button class="btn btn-primary">{{ __('Send invitation') }}</button></div>
            </form>
        @endif
    </x-modal>

    <x-modal wire:model="editId" :title="__('Edit access')" width="max-w-2xl">
        <form wire:submit="saveMember" class="space-y-5">
            <x-field :label="__('Role')" for="er"><select id="er" wire:model.live="edit.role" class="input">
                @foreach (config('kbi.assignable_roles') as $r)<option value="{{ $r }}">{{ __(ucfirst($r)) }} — {{ __('role_help.'.$r) }}</option>@endforeach</select></x-field>
            @if ($branches->count() > 1)
                <fieldset><legend class="label">{{ __('Branches') }} <span class="font-normal text-muted">({{ __('none selected = all') }})</span></legend>
                    <div class="flex flex-wrap gap-3">@foreach ($branches as $br)<label class="inline-flex items-center gap-2 text-[15px]"><input type="checkbox" value="{{ $br->id }}" wire:model="edit.branches" class="checkbox"> {{ $br->name }}</label>@endforeach</div></fieldset>
            @endif
            <fieldset>
                <legend class="label">{{ __('Permissions') }}</legend>
                <p class="hint !mt-0 mb-3">{{ __('Ticked = allowed. Changes from the role default are saved as exceptions.') }}</p>
                <div class="grid sm:grid-cols-2 gap-x-6 gap-y-2" x-data="{ defaults: @js($roleDefaults), grant: $wire.entangle('edit.grant'), revoke: $wire.entangle('edit.revoke') }">
                    @foreach (array_diff(config('kbi.permissions'), ['employees.manage', 'settings.manage']) as $p)
                        <label class="inline-flex items-center gap-2 text-[15px]">
                            <input type="checkbox" class="checkbox"
                                   :checked="(defaults.includes('{{ $p }}') && !revoke.includes('{{ $p }}')) || grant.includes('{{ $p }}')"
                                   @change="const on = $event.target.checked, d = defaults.includes('{{ $p }}');
                                            grant = grant.filter(x => x !== '{{ $p }}'); revoke = revoke.filter(x => x !== '{{ $p }}');
                                            if (on && !d) grant.push('{{ $p }}'); if (!on && d) revoke.push('{{ $p }}');">
                            {{ __('permission.'.$p) }}
                        </label>
                    @endforeach
                </div>
            </fieldset>
            <div class="flex justify-end gap-2"><button type="button" class="btn btn-secondary" wire:click="$set('editId', null)">{{ __('Cancel') }}</button><button class="btn btn-primary">{{ __('Save') }}</button></div>
        </form>
    </x-modal>
</div>
