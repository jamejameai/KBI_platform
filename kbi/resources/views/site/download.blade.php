<x-layouts.site :title="__('Download')" :description="__('Download the KBI Android app.')">
    <section class="mx-auto max-w-3xl px-5 pt-16 sm:pt-24 text-center">
        <p class="eyebrow">{{ __('Download') }}</p>
        @if ($release)
            <h1 class="mt-3 text-[36px] sm:text-[48px] font-bold tracking-tight">{{ __('KBI for Android') }}</h1>
            <p class="mt-3 text-muted">{{ __('Version :v · :size MB · released :d', ['v' => $release->version, 'size' => number_format($release->file_size / 1048576, 1), 'd' => local_time($release->released_at, 'd M Y')]) }}</p>
            <a href="{{ route('download.apk', $release) }}" class="btn btn-primary btn-lg mt-8">{{ icon_svg('download', 'h-5 w-5') }} {{ __('Download APK') }}</a>
            @if (loc($release, 'notes'))
                <div class="mt-10 text-left card card-pad bg-mist"><h2 class="font-semibold">{{ __('What’s new') }}</h2><p class="mt-2 text-muted whitespace-pre-line">{{ loc($release, 'notes') }}</p></div>
            @endif
            <p class="mt-6 text-[13px] text-muted break-all">SHA-256: {{ $release->checksum_sha256 }}</p>
        @else
            <h1 class="mt-3 text-[36px] sm:text-[48px] font-bold tracking-tight">{{ __('Use KBI in your browser') }}</h1>
            <p class="mt-3 text-lg text-muted">{{ __('KBI works on any phone, tablet or computer — no installation needed. A downloadable app is not available yet.') }}</p>
            <a href="{{ route('register') }}" class="btn btn-primary btn-lg mt-8">{{ __('Start free') }}</a>
        @endif
    </section>
</x-layouts.site>
