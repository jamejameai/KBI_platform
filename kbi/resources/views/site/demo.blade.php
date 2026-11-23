<x-layouts.site :title="__('AI demo')" :description="__('Try the KBI assistant in Khmer or English with a sample coffee shop.')">
    <section class="mx-auto max-w-6xl px-5 pt-16 sm:pt-20">
        <div class="text-center max-w-3xl mx-auto">
            <p class="eyebrow">{{ __('AI demo') }}</p>
            <h1 class="mt-3 text-[36px] sm:text-[48px] font-bold tracking-tight">{{ __('Ask JJ about your business.') }}</h1>
            <p class="mt-3 text-lg text-muted">{{ __('This demo answers about a sample coffee shop. In your account, the assistant uses only your own records — and tells you when something has not been recorded.') }}</p>
        </div>
        <livewire:site.ai-demo />
        <div class="mt-12 text-center"><a href="{{ route('register') }}" class="btn btn-primary btn-lg">{{ __('Try it with your business') }}</a></div>
    </section>
</x-layouts.site>
