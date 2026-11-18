<x-layouts.site :title="__('Pricing')" :description="__('Simple monthly plans for Cambodian businesses. Start free.')">
    <section class="mx-auto max-w-6xl px-5 pt-16 sm:pt-24 pb-6 text-center">
        <p class="eyebrow">{{ __('Pricing') }}</p>
        <h1 class="mt-3 text-[40px] sm:text-[56px] font-bold tracking-tight">{{ __('Start free. Grow when you are ready.') }}</h1>
    </section>
    <section class="mx-auto max-w-6xl px-5">@include('site.partials.plans', ['plans' => $plans])</section>
    @if ($faq->isNotEmpty())
        <section class="mx-auto max-w-3xl px-5 py-16">
            <h2 class="text-[28px] font-bold tracking-tight text-center">{{ __('Questions') }}</h2>
            <div class="mt-8 divide-hair">
                @foreach ($faq as $f)
                    <details class="group py-4"><summary class="flex items-center justify-between gap-4 cursor-pointer list-none text-[17px] font-semibold">{{ $f->title() }}<span class="transition-transform group-open:rotate-180">{{ icon_svg('chevron-down', 'h-5 w-5 text-muted') }}</span></summary>
                        <p class="mt-2 text-muted whitespace-pre-line">{{ $f->body() }}</p></details>
                @endforeach
            </div>
        </section>
    @endif
</x-layouts.site>
