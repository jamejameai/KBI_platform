<x-layouts.auth :title="__('Workspace suspended')">
    <div class="card card-pad sm:p-8 text-center">
        <h1 class="text-2xl font-bold">{{ __('This workspace is suspended') }}</h1>
        <p class="mt-2 text-muted">{{ __(':shop is temporarily unavailable. Your data is kept safe. Please contact KBI support.', ['shop' => $business->name]) }}</p>
        <div class="mt-6 flex flex-col gap-2">
            <a href="{{ route('contact') }}" class="btn btn-primary">{{ __('Contact support') }}</a>
            <form method="POST" action="{{ route('logout') }}">@csrf<button class="btn btn-secondary w-full">{{ __('Log out') }}</button></form>
        </div>
    </div>
</x-layouts.auth>
