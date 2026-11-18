<x-layouts.site :title="__('Solutions')" :description="__('KBI adapts to cafés, restaurants, shops, clothing and electronics stores, salons and service businesses.')">
    <section class="mx-auto max-w-6xl px-5 pt-16 sm:pt-24 pb-10 text-center">
        <p class="eyebrow">{{ __('Solutions') }}</p>
        <h1 class="mt-3 text-[40px] sm:text-[56px] font-bold tracking-tight leading-tight">{{ __('One platform. Shaped to your business.') }}</h1>
        <p class="mt-4 text-lg text-muted max-w-2xl mx-auto">{{ __('Choose your business type and KBI turns on the tools you need — and hides the ones you do not.') }}</p>
    </section>
    <section class="mx-auto max-w-6xl px-5 grid sm:grid-cols-2 lg:grid-cols-3 gap-4">
        @foreach ($types as $i => $t)
            <article class="rounded-[var(--radius-card)] bg-mist p-6" x-data x-reveal style="transition-delay: {{ $i * 50 }}ms">
                <h2 class="text-lg font-semibold">{{ loc($t) }}</h2>
                <ul class="mt-4 space-y-2 text-[15px]">
                    <li class="flex gap-2">{{ icon_svg('check', 'h-4 w-4 mt-1 shrink-0') }}{{ __('Point of sale, inventory, expenses, debts & reports') }}</li>
                    @foreach ($t->capabilities as $cap)
                        <li class="flex gap-2">{{ icon_svg('check', 'h-4 w-4 mt-1 shrink-0') }}{{ __(config("kbi.capabilities.$cap")) }}</li>
                    @endforeach
                </ul>
            </article>
        @endforeach
    </section>
    <div class="text-center pt-14"><a href="{{ route('register') }}" class="btn btn-primary btn-lg">{{ __('Start free') }}</a></div>
</x-layouts.site>
