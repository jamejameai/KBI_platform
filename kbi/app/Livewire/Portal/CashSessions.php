<?php

namespace App\Livewire\Portal;

use App\Livewire\Concerns\InteractsWithBusiness;
use App\Models\Branch;
use App\Models\CashSession;
use App\Services\CashSessionService;
use App\Support\Money;
use Illuminate\Validation\ValidationException;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Title;
use Livewire\Component;

#[Layout('components.layouts.portal')]
#[Title('Cash drawer')]
class CashSessions extends Component
{
    use InteractsWithBusiness;

    protected string $permission = 'cash.manage';

    public ?int $branchId = null;

    public string $float = '';

    public string $counted = '';

    public string $note = '';

    public function mount(): void
    {
        $this->branchId = $this->branches()->firstWhere('is_main', true)?->id ?? $this->branches()->first()?->id;
    }

    private function branches()
    {
        $ids = $this->branchIds();

        return $this->business()->branches()->where('is_active', true)->when($ids, fn ($q) => $q->whereIn('id', $ids))->get();
    }

    private function parse(string $v, string $field): int
    {
        try {
            return Money::parse($v, $this->currency());
        } catch (\InvalidArgumentException) {
            throw ValidationException::withMessages([$field => __('Enter a valid amount.')]);
        }
    }

    public function open(CashSessionService $svc): void
    {
        $this->authorizeTo('cash.manage');
        $branch = Branch::query()->findOrFail($this->branchId);
        abort_unless($this->membership()->canAccessBranch($branch->id), 403);
        $svc->open($this->business(), $branch, $this->parse($this->float ?: '0', 'float'), auth()->user());
        $this->float = '';
        $this->toast(__('Cash drawer opened.'));
    }

    public function close(CashSessionService $svc): void
    {
        $this->authorizeTo('cash.manage');
        $this->validate(['counted' => ['required'], 'note' => ['nullable', 'string', 'max:250']]);
        $s = CashSession::query()->where('branch_id', $this->branchId)->whereNull('closed_at')->firstOrFail();
        $closed = $svc->close($s, $this->parse($this->counted, 'counted'), $this->note ?: null, auth()->user());
        $this->reset('counted', 'note');
        $this->toast($closed->difference_minor === 0 ? __('Drawer closed — it balances.') : __('Drawer closed with a difference of :d.', ['d' => money($closed->difference_minor)]));
    }

    public function render(CashSessionService $svc)
    {
        $open = CashSession::query()->where('branch_id', $this->branchId)->whereNull('closed_at')->with('opener')->first();

        return view('livewire.portal.cash-sessions', [
            'branches' => $this->branches(),
            'open' => $open,
            'expected' => $open ? $svc->expected($open) : 0,
            'history' => CashSession::query()->where('branch_id', $this->branchId)->whereNotNull('closed_at')->with(['opener', 'closer'])->latest('closed_at')->limit(30)->get(),
        ]);
    }
}
