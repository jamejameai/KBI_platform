<div>
    <x-page-header title="AI" subtitle="Provider status, model verification, demo behaviour and usage." />
    <div class="grid lg:grid-cols-2 gap-4 items-start">
        <section class="card card-pad">
            <h2 class="section-title">Provider</h2>
            <dl class="mt-3 divide-hair text-[15px]">
                <div class="flex justify-between py-2.5"><dt class="text-muted">Provider</dt><dd>{{ $provider }}</dd></div>
                <div class="flex justify-between py-2.5"><dt class="text-muted">Status</dt><dd><span class="badge {{ $configured ? 'badge-positive' : '' }}">{{ $configured ? 'Configured' : 'Not configured' }}</span></dd></div>
                <div class="flex justify-between py-2.5"><dt class="text-muted">Model</dt><dd class="font-mono text-sm">{{ $model ?: '— (set GROQ_MODEL)' }}</dd></div>
                <div class="flex justify-between py-2.5"><dt class="text-muted">API key</dt><dd class="font-mono text-sm">{{ $maskedKey ?: '— (set GROQ_API_KEY)' }}</dd></div>
                <div class="flex justify-between py-2.5"><dt class="text-muted">Fallback provider</dt><dd>{{ $fallback ?: 'None' }}</dd></div>
                <div class="flex justify-between py-2.5"><dt class="text-muted">Env switches</dt><dd>demo {{ $envDemo ? 'on' : 'off' }} · business {{ $envBusiness ? 'on' : 'off' }}</dd></div>
            </dl>
            <p class="hint">Keys and model ids are set in the server environment, never in the browser or database. Without a provider, KBI answers with built-in offline analysis.</p>
            <button wire:click="verifyModel" class="btn btn-secondary mt-4" wire:loading.attr="disabled">Verify model with provider</button>
            @if ($verify)<p class="mt-3 text-[15px] {{ $verify['ok'] ? 'text-positive' : 'text-negative' }}">{{ $verify['message'] }}</p>@endif
        </section>
        <form wire:submit="save" class="card card-pad space-y-4">
            <h2 class="section-title">Public demo</h2>
            <label class="flex items-center justify-between gap-4"><span class="text-[15px]">Demo assistant enabled on the website</span><input type="checkbox" wire:model="demoEnabled" class="checkbox"></label>
            <x-field label="Daily request cap (all visitors)" for="cap" error="demoDailyCap" hint="Per-visitor limits also apply (6/min, 60/day)."><input id="cap" type="number" wire:model="demoDailyCap" class="input"></x-field>
            <x-field label="Extra instruction for the assistant (optional)" for="note" error="systemNote"><textarea id="note" wire:model="systemNote" class="input" rows="3"></textarea></x-field>
            <button class="btn btn-primary">Save</button>
        </form>
    </div>
    <section class="card mt-4 overflow-hidden">
        <h2 class="section-title px-5 pt-5">Usage — last 30 days</h2>
        <div class="overflow-x-auto"><table class="table mt-2"><thead><tr><th>Scope</th><th>Status</th><th class="text-right">Requests</th><th class="text-right">Prompt tokens</th><th class="text-right">Completion tokens</th><th class="text-right">Avg latency</th></tr></thead>
            <tbody>@forelse ($stats as $s)<tr><td>{{ $s->scope }}</td><td>{{ $s->status }}</td><td class="text-right tabular-nums">{{ $s->c }}</td><td class="text-right tabular-nums">{{ number_format((int) $s->pt) }}</td><td class="text-right tabular-nums">{{ number_format((int) $s->ct) }}</td><td class="text-right tabular-nums">{{ (int) $s->lat }} ms</td></tr>
            @empty<tr><td colspan="6" class="text-muted">No usage yet.</td></tr>@endforelse</tbody></table></div>
    </section>
    <section class="card mt-4 overflow-hidden">
        <h2 class="section-title px-5 pt-5">Recent errors</h2>
        <ul class="mt-2 divide-hair text-sm">@forelse ($aiErrors as $e)<li class="px-5 py-2.5 flex justify-between"><span>{{ $e->provider }} · {{ $e->error_code }} · {{ $e->scope }}</span><span class="text-muted tabular-nums">{{ local_time($e->created_at, 'd M H:i') }}</span></li>
            @empty<li class="px-5 py-4 text-muted">No errors.</li>@endforelse</ul>
    </section>
</div>
