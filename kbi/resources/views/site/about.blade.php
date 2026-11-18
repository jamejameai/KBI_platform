<x-layouts.site :title="__('About')" :description="__('KBI is built in Cambodia to help small and medium businesses run on real numbers.')">
    <section class="mx-auto max-w-3xl px-5 pt-16 sm:pt-24">
        <p class="eyebrow">{{ __('About KBI') }}</p>
        <h1 class="mt-3 text-[40px] sm:text-[52px] font-bold tracking-tight leading-tight">{{ ($cms['mission'] ?? null)?->title() ?: __('Better decisions for every Cambodian business.') }}</h1>
        <div class="mt-6 text-lg text-muted space-y-4 whitespace-pre-line">{{ ($cms['mission'] ?? null)?->body() ?: __("Most small businesses in Cambodia run on notebooks, chat messages and memory. That works — until you need to know whether you are actually making money, what to reorder, or who still owes you.\n\nKBI brings selling, stock, ordering and money together in one simple tool, in Khmer and English, so owners can see the truth about their business and act on it.") }}</div>
    </section>
    <section class="mx-auto max-w-5xl px-5 py-16 grid sm:grid-cols-3 gap-8">
        @foreach ([[__('Honest numbers'), __('KBI never invents figures. Profit is labelled as an estimate, and the assistant says so when data is missing.')], [__('Your data is yours'), __('Isolated per business, exportable on every plan, and private from KBI staff unless you grant access.')], [__('Made for Cambodia'), __('Dollars and riel, Khmer text everywhere, Telegram alerts and KHQR-ready payment records.')]] as [$t, $b])
            <div x-data x-reveal><h2 class="font-semibold text-lg">{{ $t }}</h2><p class="mt-2 text-muted">{{ $b }}</p></div>
        @endforeach
    </section>
</x-layouts.site>
