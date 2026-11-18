<div>
    <x-page-header title="Website content" subtitle="Public website text in English and Khmer, plus announcements." />
    <div class="grid lg:grid-cols-[1fr_380px] gap-4 items-start">
        <section>
            <div class="flex flex-wrap items-center gap-2 mb-3">
                <div class="segmented" role="tablist">@foreach ($pages as $p)<button type="button" role="tab" wire:click="$set('page', '{{ $p }}')" aria-selected="{{ $page === $p ? 'true' : 'false' }}">{{ $p }}</button>@endforeach</div>
                <button wire:click="editBlock" class="btn btn-secondary btn-sm ml-auto">{{ icon_svg('plus', 'h-4 w-4') }} Block</button>
            </div>
            <div class="card overflow-hidden">
                @forelse ($blocks as $bl)
                    <div class="px-5 py-3.5 flex gap-4 {{ $loop->first ? '' : 'border-t border-line' }} {{ $bl->is_published ? '' : 'opacity-50' }}">
                        <div class="flex-1 min-w-0"><p class="text-[12.5px] text-muted">{{ $bl->key }}</p><p class="font-medium truncate">{{ $bl->title_en }}</p><p class="text-[13px] text-muted truncate" lang="km">{{ $bl->title_km }}</p></div>
                        <button wire:click="editBlock({{ $bl->id }})" class="btn btn-ghost btn-sm">Edit</button>
                        <button wire:click="deleteBlock({{ $bl->id }})" wire:confirm="Delete this block?" class="btn btn-ghost btn-sm text-negative">Delete</button>
                    </div>
                @empty
                    <x-empty icon="file-text" title="No content blocks on this page" />
                @endforelse
            </div>
        </section>
        <section>
            <div class="flex items-center justify-between mb-3"><h2 class="section-title">Announcements</h2><button wire:click="editAnn" class="btn btn-secondary btn-sm">{{ icon_svg('plus', 'h-4 w-4') }} New</button></div>
            <div class="card overflow-hidden">
                @forelse ($announcements as $a)
                    <button wire:click="editAnn({{ $a->id }})" class="w-full text-left px-5 py-3 {{ $loop->first ? '' : 'border-t border-line' }} hover:bg-mist/60">
                        <p class="font-medium">{{ $a->title_en }}</p><p class="text-[13px] text-muted">{{ $a->audience }} · {{ $a->is_published ? 'published' : 'draft' }}</p></button>
                @empty
                    <p class="px-5 py-5 text-sm text-muted">No announcements.</p>
                @endforelse
            </div>
        </section>
    </div>

    <x-modal wire:model="blockId" title="Content block" width="max-w-2xl">
        <form wire:submit="saveBlock" class="space-y-4">
            <div class="grid grid-cols-3 gap-3">
                <x-field label="Page" for="bp" error="block.page"><input id="bp" wire:model="block.page" class="input"></x-field>
                <x-field label="Key" for="bk" error="block.key"><input id="bk" wire:model="block.key" class="input"></x-field>
                <x-field label="Sort" for="bs"><input id="bs" type="number" wire:model="block.sort" class="input"></x-field>
            </div>
            <div class="grid grid-cols-2 gap-3">
                <x-field label="Title (EN)" for="bte"><input id="bte" wire:model="block.title_en" class="input"></x-field>
                <x-field label="Title (KM)" for="btk"><input id="btk" wire:model="block.title_km" class="input" lang="km"></x-field>
                <x-field label="Body (EN)" for="bbe"><textarea id="bbe" wire:model="block.body_en" class="input" rows="5"></textarea></x-field>
                <x-field label="Body (KM)" for="bbk"><textarea id="bbk" wire:model="block.body_km" class="input" rows="5" lang="km"></textarea></x-field>
            </div>
            <label class="inline-flex items-center gap-2 text-[15px]"><input type="checkbox" wire:model="block.is_published" class="checkbox"> Published</label>
            <div class="flex justify-end gap-2"><button type="button" class="btn btn-secondary" wire:click="$set('blockId', null)">Cancel</button><button class="btn btn-primary">Save</button></div>
        </form>
    </x-modal>
    <x-modal wire:model="annId" title="Announcement" width="max-w-2xl">
        <form wire:submit="saveAnn" class="space-y-4">
            <div class="grid grid-cols-2 gap-3">
                <x-field label="Title (EN)" for="ate" error="ann.title_en"><input id="ate" wire:model="ann.title_en" class="input"></x-field>
                <x-field label="Title (KM)" for="atk"><input id="atk" wire:model="ann.title_km" class="input" lang="km"></x-field>
                <x-field label="Body (EN)" for="abe"><textarea id="abe" wire:model="ann.body_en" class="input" rows="4"></textarea></x-field>
                <x-field label="Body (KM)" for="abk"><textarea id="abk" wire:model="ann.body_km" class="input" rows="4" lang="km"></textarea></x-field>
            </div>
            <div class="flex gap-4 items-center"><select wire:model="ann.audience" class="input w-auto" aria-label="Audience"><option value="public">Public website</option><option value="businesses">Business portal</option></select>
                <label class="inline-flex items-center gap-2 text-[15px]"><input type="checkbox" wire:model="ann.is_published" class="checkbox"> Published</label></div>
            <div class="flex justify-end gap-2"><button type="button" class="btn btn-secondary" wire:click="$set('annId', null)">Cancel</button><button class="btn btn-primary">Save</button></div>
        </form>
    </x-modal>
</div>
