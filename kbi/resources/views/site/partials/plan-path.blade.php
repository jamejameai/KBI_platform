{{--
    Home pricing as a growth path (resources/js/pricing/plan-path.js): a line runs from plan to plan and fills
    as you scroll; each plan lights up in turn and its price counts up. The first plan lists what it includes,
    every later plan only what it adds. Plans and limits come from the database (Admin → Plans).
    Without JavaScript or with reduced motion everything shows complete.
--}}
@php($steps = \App\Support\PlanPath::steps($plans))
@if (! $steps)
    <p class="mt-10 text-center text-muted">{{ __('Plans will be announced soon.') }}</p>
@else
    <div class="path" x-data="kbiPlanPath" style="--count: {{ count($steps) }}">
        <ol class="path-stops">
            @foreach ($steps as $i => $step)
                @php($plan = $step['plan'])
                <li @class(['path-stop', 'is-featured' => $step['featured']]) style="--i: {{ $i }}">
                    <span class="path-line" aria-hidden="true"><i></i></span>
                    <span class="path-dot" aria-hidden="true"></span>
                    <div class="path-body">
                        <p class="path-tag">{{ $i === 0 ? __('Start here') : '' }}</p>
                        <h3 class="path-name">{{ $plan->name() }}</h3>
                        <p class="path-price">
                            <span class="path-amount" data-price="{{ number_format($plan->price_minor / 100, 2, '.', '') }}">{{ money($plan->price_minor, $plan->currency) }}</span>
                            <span class="path-period">/ {{ trans_choice('month|:n months', $plan->billing_period_months, ['n' => $plan->billing_period_months]) }}</span>
                        </p>
                        <p class="path-trial">@if ($plan->trial_days && $plan->price_minor){{ __(':n-day free trial', ['n' => $plan->trial_days]) }}@endif</p>
                        <p class="path-desc">{{ loc($plan, 'description') }}</p>
                        @if ($step['after'])<p class="path-after">{{ __('Everything in :plan, plus', ['plan' => $step['after']]) }}</p>@endif
                        <ul class="path-unlocks">
                            @foreach ($step['unlocks'] as $unlock)
                                <li>{{ icon_svg('check', 'h-4 w-4') }}<span>{{ $unlock }}</span></li>
                            @endforeach
                        </ul>
                        <a href="{{ route('register', ['plan' => $plan->slug]) }}" @class(['btn path-cta', 'btn-primary' => $step['featured'], 'btn-secondary' => ! $step['featured']])>{{ $plan->price_minor ? __('Start trial') : __('Start free') }}</a>
                    </div>
                </li>
            @endforeach
        </ol>
        <p class="mt-8 text-center text-[13px] text-muted">{{ __('Prices in US dollars. If a paid plan ends, your data stays safe and exportable on the free plan.') }}</p>
    </div>
@endif
