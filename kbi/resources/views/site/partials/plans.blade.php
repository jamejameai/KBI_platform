{{-- Plans come from the database (Admin → Plans); nothing is hardcoded here. --}}
@if ($plans->isEmpty())
    <p class="mt-10 text-center text-muted">{{ __('Plans will be announced soon.') }}</p>
@else
    @php($featured = $plans->count() > 2 ? $plans->sortByDesc('price_minor')->skip(1)->first()?->id : null)
    <div class="mt-10 grid sm:grid-cols-2 {{ $plans->count() >= 4 ? 'lg:grid-cols-4' : 'lg:grid-cols-3' }} gap-4">
        @foreach ($plans as $p)
            @php($map = $p->entitlementMap())
            @php($dark = $p->id === $featured)
            <div class="rounded-[var(--radius-card)] p-6 flex flex-col {{ $dark ? 'bg-ink text-white' : 'bg-mist' }}" x-data x-reveal style="transition-delay: {{ $loop->index * 60 }}ms">
                <h3 class="font-semibold">{{ $p->name() }}</h3>
                <p class="mt-1 text-[14px] {{ $dark ? 'text-white/70' : 'text-muted' }} min-h-10">{{ loc($p, 'description') }}</p>
                <p class="mt-4"><span class="text-[36px] font-bold tabular-nums tracking-tight">{{ money($p->price_minor, $p->currency) }}</span>
                    <span class="text-sm {{ $dark ? 'text-white/70' : 'text-muted' }}">/ {{ trans_choice('month|:n months', $p->billing_period_months, ['n' => $p->billing_period_months]) }}</span></p>
                <p class="text-[13px] min-h-5 {{ $dark ? 'text-white/70' : 'text-muted' }}">@if ($p->trial_days && $p->price_minor){{ __(':n-day free trial', ['n' => $p->trial_days]) }}@endif</p>
                <ul class="mt-5 space-y-2 text-[15px] flex-1">
                    @foreach (config('kbi.entitlements') as $key => $def)
                        @php($v = array_key_exists($key, $map) ? $map[$key] : ($def['type'] === 'feature' ? '0' : null))
                        @if ($def['type'] === 'feature')
                            <li class="flex items-start gap-2 {{ $v === '1' ? '' : 'opacity-45' }}">{{ icon_svg($v === '1' ? 'check' : 'minus', 'h-4 w-4 mt-1 shrink-0') }}<span>{{ __($def['label']) }}</span></li>
                        @else
                            <li class="flex items-start gap-2">{{ icon_svg('check', 'h-4 w-4 mt-1 shrink-0') }}<span>{{ $v === null ? __('Unlimited') : $v }} · {{ __($def['label']) }}</span></li>
                        @endif
                    @endforeach
                </ul>
                <a href="{{ route('register', ['plan' => $p->slug]) }}" class="btn mt-6 {{ $dark ? 'bg-white text-ink hover:bg-white/90' : 'btn-primary' }}">{{ $p->price_minor ? __('Start trial') : __('Start free') }}</a>
            </div>
        @endforeach
    </div>
    <p class="mt-6 text-center text-[13px] text-muted">{{ __('Prices in US dollars. If a paid plan ends, your data stays safe and exportable on the free plan.') }}</p>
@endif
