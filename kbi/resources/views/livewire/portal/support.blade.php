<div class="max-w-3xl">
    <x-page-header :title="__('Help & support')" :subtitle="__('Questions, problems or ideas — the KBI team reads every message.')" />
    @foreach ($announcements as $a)
        <div class="card card-pad mb-3"><p class="eyebrow">{{ __('Announcement') }}</p><p class="font-semibold mt-1">{{ loc($a, 'title') }}</p><p class="text-[15px] text-muted mt-1 whitespace-pre-line">{{ loc($a, 'body') }}</p></div>
    @endforeach
    <form wire:submit="send" class="card card-pad space-y-4 mb-6">
        <x-field :label="__('Subject')" for="ss" error="subject"><input id="ss" wire:model="subject" class="input"></x-field>
        <x-field :label="__('Message')" for="sb" error="body"><textarea id="sb" wire:model="body" class="input" rows="5"></textarea></x-field>
        <div class="flex justify-end"><button class="btn btn-primary" wire:loading.attr="disabled">{{ __('Send') }}</button></div>
    </form>
    @if ($requests->isNotEmpty())
        <h2 class="section-title mb-3">{{ __('Your messages') }}</h2>
        <div class="space-y-3">
            @foreach ($requests as $r)
                <div class="card card-pad">
                    <div class="flex justify-between gap-3"><p class="font-medium">{{ $r->subject }}</p><span class="badge {{ $r->status === 'answered' ? 'badge-positive' : '' }}">{{ __('support_status.'.$r->status) }}</span></div>
                    <p class="text-[13px] text-muted">{{ local_time($r->created_at) }}</p>
                    <p class="mt-2 text-[15px] whitespace-pre-line">{{ $r->body }}</p>
                    @if ($r->admin_reply)<div class="mt-3 rounded-[var(--radius-md)] bg-sage p-3 text-[15px] whitespace-pre-line"><span class="font-semibold">KBI:</span> {{ $r->admin_reply }}</div>@endif
                </div>
            @endforeach
        </div>
    @endif
</div>
