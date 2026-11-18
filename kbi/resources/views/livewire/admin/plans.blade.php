<div>
    <x-page-header title="Plans" subtitle="Names, prices, trials and limits are configured here and used everywhere.">
        <x-slot:actions><button wire:click="edit" class="btn btn-primary">{{ icon_svg('plus', 'h-4 w-4') }} New plan</button></x-slot:actions>
    </x-page-header>
    <div class="grid sm:grid-cols-2 xl:grid-cols-4 gap-3">
        @foreach ($plans as $p)
            @php($map = $p->entitlementMap())
            <div class="card card-pad {{ $p->is_active ? '' : 'opacity-60' }}">
                <div class="flex items-start justify-between gap-2"><p class="font-semibold">{{ $p->name_en }}</p>
                    <div class="flex gap-1">@if ($p->is_default)<span class="badge">default</span>@endif @unless ($p->is_public)<span class="badge">hidden</span>@endunless</div></div>
                <p class="text-[13px] text-muted">{{ $p->name_km }} · /{{ $p->slug }}</p>
                <p class="mt-2 text-2xl font-bold tabular-nums">{{ money($p->price_minor, $p->currency) }}<span class="text-sm font-normal text-muted"> / {{ $p->billing_period_months }} mo</span></p>
                <p class="text-[13px] text-muted">{{ $p->trial_days }}-day trial · {{ $usage[$p->id] ?? 0 }} businesses</p>
                <ul class="mt-3 space-y-1 text-[13px]">
                    @foreach (config('kbi.entitlements') as $k => $def)
                        <li class="flex justify-between"><span class="text-muted">{{ $def['label'] }}</span><span>{{ $def['type'] === 'feature' ? (($map[$k] ?? '0') === '1' ? 'Yes' : 'No') : (array_key_exists($k, $map) && $map[$k] !== null ? $map[$k] : '∞') }}</span></li>
                    @endforeach
                </ul>
                <button wire:click="edit({{ $p->id }})" class="btn btn-secondary btn-sm w-full mt-4">Edit</button>
            </div>
        @endforeach
    </div>

    <x-modal wire:model="editId" title="Plan" width="max-w-2xl">
        <form wire:submit="save" class="space-y-4">
            <div class="grid grid-cols-3 gap-3">
                <x-field label="Slug" for="ps" error="form.slug"><input id="ps" wire:model="form.slug" class="input"></x-field>
                <x-field label="Name (EN)" for="pe" error="form.name_en"><input id="pe" wire:model="form.name_en" class="input"></x-field>
                <x-field label="Name (KM)" for="pk" error="form.name_km"><input id="pk" wire:model="form.name_km" class="input" lang="km"></x-field>
            </div>
            <div class="grid grid-cols-2 gap-3">
                <x-field label="Description (EN)" for="pde"><input id="pde" wire:model="form.description_en" class="input"></x-field>
                <x-field label="Description (KM)" for="pdk"><input id="pdk" wire:model="form.description_km" class="input" lang="km"></x-field>
            </div>
            <div class="grid grid-cols-4 gap-3">
                <x-field label="Price" for="pp" error="form.price"><input id="pp" wire:model="form.price" class="input tabular-nums"></x-field>
                <x-field label="Currency" for="pc"><select id="pc" wire:model="form.currency" class="input"><option>USD</option><option>KHR</option></select></x-field>
                <x-field label="Months / period" for="pm" error="form.billing_period_months"><input id="pm" type="number" wire:model="form.billing_period_months" class="input"></x-field>
                <x-field label="Trial days" for="pt" error="form.trial_days"><input id="pt" type="number" wire:model="form.trial_days" class="input"></x-field>
            </div>
            <div class="flex flex-wrap gap-5 text-[15px]">
                <label class="inline-flex items-center gap-2"><input type="checkbox" wire:model="form.is_active" class="checkbox"> Active</label>
                <label class="inline-flex items-center gap-2"><input type="checkbox" wire:model="form.is_public" class="checkbox"> Shown on pricing page</label>
                <label class="inline-flex items-center gap-2"><input type="checkbox" wire:model="form.is_default" class="checkbox"> Default (fallback when a plan lapses)</label>
                <label class="inline-flex items-center gap-2">Sort <input type="number" wire:model="form.sort" class="input !h-8 w-20"></label>
            </div>
            <fieldset class="rounded-[var(--radius-md)] ring-1 ring-inset ring-line p-4">
                <legend class="px-1 text-sm font-semibold">Entitlements</legend>
                <div class="grid sm:grid-cols-2 gap-3">
                    @foreach (config('kbi.entitlements') as $k => $def)
                        @if ($def['type'] === 'feature')
                            <label class="inline-flex items-center gap-2 text-[15px]"><input type="checkbox" wire:model="ent.{{ $k }}" class="checkbox"> {{ $def['label'] }}</label>
                        @else
                            <label class="text-[15px]">{{ $def['label'] }} <input type="number" min="0" wire:model="ent.{{ $k }}" class="input !h-9 mt-1" placeholder="Unlimited"></label>
                        @endif
                    @endforeach
                </div>
            </fieldset>
            <div class="flex justify-end gap-2"><button type="button" class="btn btn-secondary" wire:click="$set('editId', null)">Cancel</button><button class="btn btn-primary">Save plan</button></div>
        </form>
    </x-modal>
</div>
