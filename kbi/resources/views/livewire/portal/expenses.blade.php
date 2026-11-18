<div>
    <x-page-header :title="__('Expenses')" :subtitle="__('Rent, salaries, utilities and everything else you spend.')">
        <x-slot:actions>
            @if ($canManage)<button wire:click="$set('showForm', true)" class="btn btn-primary">{{ icon_svg('plus', 'h-4 w-4') }} {{ __('Add expense') }}</button>@endif
        </x-slot:actions>
    </x-page-header>

    <div class="flex flex-wrap gap-2 mb-4">
        <div class="segmented" role="tablist">
            @foreach (['today' => __('Today'), 'this_week' => __('This week'), 'this_month' => __('This month'), 'last_month' => __('Last month')] as $k => $label)
                <button type="button" role="tab" wire:click="$set('period', '{{ $k }}')" aria-selected="{{ $period === $k ? 'true' : 'false' }}">{{ $label }}</button>
            @endforeach
        </div>
        <select wire:model.live="category" class="input !h-10 w-auto" aria-label="{{ __('Category') }}">
            <option value="">{{ __('All categories') }}</option>
            @foreach ($categories as $c)<option value="{{ $c->id }}">{{ loc($c) }}</option>@endforeach
        </select>
    </div>

    <div class="grid lg:grid-cols-3 gap-4 items-start">
        <div class="lg:col-span-2 card overflow-hidden">
            @if ($expenses->isEmpty())
                <x-empty icon="wallet" :title="__('No expenses in this period')" />
            @else
                <ul class="divide-hair">
                    @foreach ($expenses as $e)
                        <li class="px-5 py-3.5 flex items-center gap-4 {{ $e->voided_at ? 'opacity-50' : '' }}" wire:key="e-{{ $e->id }}">
                            <div class="flex-1 min-w-0">
                                <p class="font-medium truncate">{{ $e->description ?: ($e->category ? loc($e->category) : __('Expense')) }}</p>
                                <p class="text-[13px] text-muted">{{ local_time($e->spent_on, 'd M Y') }} · {{ $e->category ? loc($e->category) : __('Uncategorised') }}{{ $e->user ? ' · '.$e->user->name : '' }}
                                    @if ($e->voided_at)· <span class="text-negative">{{ __('Voided') }}: {{ $e->void_reason }}</span>@endif</p>
                            </div>
                            @if ($e->receipt_path)<a href="{{ route('app.expenses.receipt', $e) }}" target="_blank" class="btn btn-ghost btn-icon btn-sm" aria-label="{{ __('View receipt') }}">{{ icon_svg('file-text', 'h-4 w-4') }}</a>@endif
                            <div class="text-right">
                                <p class="font-semibold tabular-nums">{{ money($e->amount_minor, $e->currency) }}</p>
                                @if ($e->currency !== tenant()->base_currency)<p class="text-[12.5px] text-muted tabular-nums">≈ {{ money($e->base_amount_minor) }}</p>@endif
                            </div>
                            @if ($canManage && ! $e->voided_at)
                                <button wire:click="$set('voidId', {{ $e->id }})" class="btn btn-ghost btn-sm" aria-label="{{ __('Void expense') }}">{{ __('Void') }}</button>
                            @endif
                        </li>
                    @endforeach
                </ul>
                <div class="px-4 py-3 border-t border-line">{{ $expenses->links() }}</div>
            @endif
        </div>
        <section class="card card-pad">
            <p class="text-[13px] font-medium text-muted">{{ __('Total') }}</p>
            <p class="stat-value mt-1">{{ money($total) }}</p>
            @php($max = max(1, $byCategory->max()))
            <div class="mt-5 space-y-3">
                @foreach ($byCategory->sortDesc() as $catId => $sum)
                    @php($cat = $categories->firstWhere('id', $catId))
                    <div>
                        <div class="flex justify-between text-sm"><span>{{ $cat ? loc($cat) : __('Uncategorised') }}</span><span class="tabular-nums">{{ money((int) $sum) }}</span></div>
                        <div class="mt-1 h-1.5 rounded-full bg-mist"><div class="h-full rounded-full bg-ink" style="width: {{ $sum / $max * 100 }}%"></div></div>
                    </div>
                @endforeach
            </div>
        </section>
    </div>

    <x-modal wire:model="showForm" :title="__('Add expense')">
        <form wire:submit="save" class="space-y-4">
            <div class="grid grid-cols-3 gap-3">
                <x-field class="col-span-2" :label="__('Amount')" for="ea" error="form.amount"><input id="ea" wire:model="form.amount" class="input tabular-nums text-lg" inputmode="decimal" autofocus></x-field>
                <x-field :label="__('Currency')" for="ec"><select id="ec" wire:model="form.currency" class="input"><option>USD</option><option>KHR</option></select></x-field>
            </div>
            <div class="grid grid-cols-2 gap-3">
                <x-field :label="__('Date')" for="ed" error="form.spent_on"><input id="ed" type="date" wire:model="form.spent_on" class="input"></x-field>
                <x-field :label="__('Category')" for="ecat"><select id="ecat" wire:model="form.expense_category_id" class="input"><option value="">{{ __('None') }}</option>
                    @foreach ($categories as $c)<option value="{{ $c->id }}">{{ loc($c) }}</option>@endforeach</select></x-field>
            </div>
            <div class="flex gap-2"><input wire:model="newCategory" class="input h-9 text-sm" placeholder="{{ __('New category') }}" aria-label="{{ __('New category') }}"><button type="button" wire:click="addCategory" class="btn btn-secondary btn-sm h-9">{{ __('Add') }}</button></div>
            <x-field :label="__('Description')" for="edesc" error="form.description"><input id="edesc" wire:model="form.description" class="input"></x-field>
            @if ($branches->count() > 1)
                <x-field :label="__('Branch')" for="eb"><select id="eb" wire:model="form.branch_id" class="input"><option value="">{{ __('Whole business') }}</option>@foreach ($branches as $br)<option value="{{ $br->id }}">{{ $br->name }}</option>@endforeach</select></x-field>
            @endif
            <x-field :label="__('Receipt photo (optional)')" error="receipt"><input type="file" wire:model="receipt" accept="image/*,application/pdf" capture="environment" class="block w-full text-sm"></x-field>
            <label class="flex items-center gap-2 text-[15px]"><input type="checkbox" wire:model="form.paid_from_cash_drawer" class="checkbox"> {{ __('Paid from the cash drawer') }}</label>
            <div class="flex justify-end gap-2"><button type="button" class="btn btn-secondary" wire:click="$set('showForm', false)">{{ __('Cancel') }}</button><button class="btn btn-primary" wire:loading.attr="disabled">{{ __('Save') }}</button></div>
        </form>
    </x-modal>

    <x-modal wire:model="voidId" :title="__('Void expense')">
        <form wire:submit="void" class="space-y-4">
            <p class="text-[15px] text-muted">{{ __('Voided expenses stay in your history but are no longer counted.') }}</p>
            <x-field :label="__('Reason')" for="vr" error="voidReason"><input id="vr" wire:model="voidReason" class="input"></x-field>
            <div class="flex justify-end gap-2"><button type="button" class="btn btn-secondary" wire:click="$set('voidId', null)">{{ __('Cancel') }}</button><button class="btn btn-danger">{{ __('Void') }}</button></div>
        </form>
    </x-modal>
</div>
