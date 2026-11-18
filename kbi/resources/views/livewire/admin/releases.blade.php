<div>
    <x-page-header title="App releases" subtitle="Android APKs offered on the public download page. Nothing is shown publicly until a release is active." />
    <div class="grid lg:grid-cols-[380px_1fr] gap-4 items-start">
        <form wire:submit="upload" class="card card-pad space-y-4">
            <h2 class="section-title">Upload release</h2>
            <x-field label="APK file" error="apk"><input type="file" wire:model="apk" accept=".apk,application/vnd.android.package-archive" class="block w-full text-sm"></x-field>
            <div wire:loading wire:target="apk" class="text-sm text-muted">Uploading…</div>
            <div class="grid grid-cols-2 gap-3">
                <x-field label="Version" for="rv" error="form.version"><input id="rv" wire:model="form.version" class="input" placeholder="1.4.0"></x-field>
                <x-field label="Build number" for="rb" error="form.build_number"><input id="rb" type="number" wire:model="form.build_number" class="input"></x-field>
            </div>
            <x-field label="Release notes (EN)" for="rne"><textarea id="rne" wire:model="form.notes_en" class="input" rows="3"></textarea></x-field>
            <x-field label="Release notes (KM)" for="rnk"><textarea id="rnk" wire:model="form.notes_km" class="input" rows="3" lang="km"></textarea></x-field>
            <label class="inline-flex items-center gap-2 text-[15px]"><input type="checkbox" wire:model="form.activate" class="checkbox"> Make this the active release</label>
            <button class="btn btn-primary w-full" wire:loading.attr="disabled">Upload</button>
        </form>
        <div class="card overflow-hidden">
            @forelse ($releases as $r)
                <div class="px-5 py-4 flex flex-wrap items-center gap-4 {{ $loop->first ? '' : 'border-t border-line' }}">
                    <div class="flex-1 min-w-[180px]"><p class="font-semibold">v{{ $r->version }} <span class="font-normal text-muted">({{ $r->build_number }})</span> @if ($r->is_active)<span class="badge badge-positive ml-1">active</span>@endif</p>
                        <p class="text-[13px] text-muted">{{ number_format($r->file_size / 1048576, 1) }} MB · {{ local_time($r->released_at, 'd M Y') }} · {{ number_format($r->download_count) }} downloads</p>
                        <p class="text-[12px] text-muted font-mono break-all">sha256 {{ $r->checksum_sha256 }}</p></div>
                    @if ($r->is_active)<button wire:click="deactivate({{ $r->id }})" class="btn btn-ghost btn-sm">Deactivate</button>
                    @else<button wire:click="activate({{ $r->id }})" class="btn btn-secondary btn-sm">Activate</button>@endif
                </div>
            @empty
                <x-empty icon="smartphone" title="No releases yet" text="The public download page stays hidden until you upload and activate a release." />
            @endforelse
        </div>
    </div>
</div>
