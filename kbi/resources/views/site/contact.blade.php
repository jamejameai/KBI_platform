<x-layouts.site :title="__('Contact')" :description="__('Questions about KBI for your business? Send us a message.')">
    <section class="mx-auto max-w-5xl px-5 pt-16 sm:pt-24 grid lg:grid-cols-[1fr_1.2fr] gap-10">
        <div>
            <p class="eyebrow">{{ __('Contact') }}</p>
            <h1 class="mt-3 text-[40px] sm:text-[48px] font-bold tracking-tight leading-tight">{{ __('Let’s talk about your business.') }}</h1>
            <p class="mt-4 text-lg text-muted">{{ __('Tell us what you sell and how you work today. We reply in Khmer or English.') }}</p>
        </div>
        <livewire:site.contact-form />
    </section>
</x-layouts.site>
