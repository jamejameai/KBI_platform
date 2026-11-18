<div>
    <x-page-header title="Inbox" />
    <div class="segmented mb-4" role="tablist">
        <button type="button" role="tab" wire:click="$set('tab', 'inquiries')" aria-selected="{{ $tab === 'inquiries' ? 'true' : 'false' }}">Website inquiries</button>
        <button type="button" role="tab" wire:click="$set('tab', 'support')" aria-selected="{{ $tab === 'support' ? 'true' : 'false' }}">Support requests</button>
    </div>
    <div class="space-y-3">
        @if ($tab === 'inquiries')
            @forelse ($inquiries as $i)
                <div class="card card-pad" wire:key="i-{{ $i->id }}">
                    <div class="flex flex-wrap justify-between gap-3">
                        <div><p class="font-semibold">{{ $i->name }} @if ($i->business_name)<span class="font-normal text-muted">· {{ $i->business_name }}</span>@endif</p>
                            <p class="text-[13px] text-muted">{{ collect([$i->email, $i->phone])->filter()->implode(' · ') }} · {{ local_time($i->created_at) }}</p></div>
                        <select class="input !h-9 !w-auto" aria-label="Status" wire:change="setInquiry({{ $i->id }}, $event.target.value)">
                            @foreach (['new' => 'New', 'in_progress' => 'In progress', 'closed' => 'Closed'] as $k => $l)<option value="{{ $k }}" @selected($i->status === $k)>{{ $l }}</option>@endforeach
                        </select>
                    </div>
                    <p class="mt-3 text-[15px] whitespace-pre-line">{{ $i->message }}</p>
                </div>
            @empty
                <div class="card"><x-empty icon="mail" title="No inquiries yet" /></div>
            @endforelse
        @else
            @forelse ($requests as $r)
                <div class="card card-pad" wire:key="r-{{ $r->id }}">
                    <div class="flex flex-wrap justify-between gap-3">
                        <div><p class="font-semibold">{{ $r->subject }}</p><p class="text-[13px] text-muted">{{ $r->business?->name }} · {{ $r->user?->email }} · {{ local_time($r->created_at) }}</p></div>
                        <span class="badge {{ $r->status === 'open' ? 'badge-dark' : '' }}">{{ $r->status }}</span>
                    </div>
                    <p class="mt-3 text-[15px] whitespace-pre-line">{{ $r->body }}</p>
                    @if ($r->admin_reply)<p class="mt-3 rounded-[var(--radius-md)] bg-mist p-3 text-[15px] whitespace-pre-line">{{ $r->admin_reply }}</p>@endif
                    <div class="mt-3 flex gap-2"><button wire:click="$set('replyId', {{ $r->id }})" class="btn btn-secondary btn-sm">Reply</button>
                        @if ($r->status !== 'closed')<button wire:click="close({{ $r->id }})" class="btn btn-ghost btn-sm">Close</button>@endif</div>
                </div>
            @empty
                <div class="card"><x-empty icon="life-buoy" title="No support requests" /></div>
            @endforelse
        @endif
    </div>
    <x-modal wire:model="replyId" title="Reply">
        <form wire:submit="sendReply" class="space-y-4">
            @if ($replying)<p class="text-sm text-muted">{{ $replying->subject }}</p>@endif
            <x-field error="reply"><textarea wire:model="reply" class="input" rows="6" aria-label="Reply"></textarea></x-field>
            <div class="flex justify-end gap-2"><button type="button" class="btn btn-secondary" wire:click="$set('replyId', null)">Cancel</button><button class="btn btn-primary">Send reply</button></div>
        </form>
    </x-modal>
</div>
