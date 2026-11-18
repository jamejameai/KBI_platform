<?php

namespace App\Livewire\Portal;

use App\Livewire\Concerns\InteractsWithBusiness;
use App\Models\Expense;
use App\Services\ExpenseService;
use App\Services\ReportService;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Title;
use Livewire\Attributes\Url;
use Livewire\Component;
use Livewire\WithFileUploads;
use Livewire\WithPagination;

#[Layout('components.layouts.portal')]
#[Title('Expenses')]
class Expenses extends Component
{
    use InteractsWithBusiness, WithFileUploads, WithPagination;

    protected string $permission = 'expenses.view';

    #[Url]
    public string $period = 'this_month';

    #[Url(except: '')]
    public string $category = '';

    public bool $showForm = false;

    public array $form = [];

    public $receipt;

    public $voidId = null;

    public string $voidReason = '';

    public string $newCategory = '';

    public function mount(): void
    {
        $this->resetForm();
    }

    private function resetForm(): void
    {
        $this->form = ['amount' => '', 'currency' => $this->currency(), 'spent_on' => now()->toDateString(), 'expense_category_id' => '',
            'branch_id' => '', 'description' => '', 'paid_from_cash_drawer' => false];
        $this->receipt = null;
    }

    public function updating($f): void
    {
        if (in_array($f, ['period', 'category'], true)) {
            $this->resetPage();
        }
    }

    public function save(ExpenseService $svc): void
    {
        $this->authorizeTo('expenses.manage');
        $this->validate([
            'form.amount' => ['required', 'string', 'max:20'], 'form.currency' => ['required', 'in:USD,KHR'],
            'form.spent_on' => ['required', 'date', 'before_or_equal:today'], 'form.expense_category_id' => ['nullable', 'integer'],
            'form.branch_id' => ['nullable', 'integer'], 'form.description' => ['nullable', 'string', 'max:250'],
            'form.paid_from_cash_drawer' => ['boolean'],
            'receipt' => ['nullable', 'file', 'mimes:jpg,jpeg,png,webp,pdf', 'max:'.config('kbi.uploads.receipt_max_kb')],
        ], [], ['form.amount' => __('amount'), 'form.spent_on' => __('date')]);
        $svc->record($this->business(), $this->form, auth()->user(), $this->receipt);
        $this->showForm = false;
        $this->resetForm();
        $this->toast(__('Expense recorded.'));
    }

    public function addCategory(): void
    {
        $this->authorizeTo('expenses.manage');
        $this->validate(['newCategory' => ['required', 'string', 'max:80']]);
        $c = $this->business()->expenseCategories()->create(['name_en' => trim($this->newCategory)]);
        $this->form['expense_category_id'] = (string) $c->id;
        $this->newCategory = '';
    }

    public function void(ExpenseService $svc): void
    {
        $this->authorizeTo('expenses.manage');
        $this->validate(['voidReason' => ['required', 'string', 'max:250']]);
        $svc->void(Expense::query()->findOrFail((int) $this->voidId), $this->voidReason, auth()->user());
        $this->reset('voidId', 'voidReason');
        $this->toast(__('Expense voided. It stays in history.'));
    }

    public function render()
    {
        [$from, $to] = ReportService::period(in_array($this->period, ['today', 'this_week', 'this_month', 'last_month', 'last_30_days'], true) ? $this->period : 'this_month');
        $q = Expense::query()->with(['category', 'user'])->whereBetween('spent_on', [$from->toDateString(), $to->toDateString()])
            ->when($this->category !== '', fn ($q) => $q->where('expense_category_id', (int) $this->category));
        $b = $this->business();

        return view('livewire.portal.expenses', [
            'expenses' => (clone $q)->latest('spent_on')->latest('id')->paginate(30),
            'total' => (int) (clone $q)->whereNull('voided_at')->sum('base_amount_minor'),
            'byCategory' => (clone $q)->whereNull('voided_at')->selectRaw('expense_category_id, SUM(base_amount_minor) t')->groupBy('expense_category_id')->pluck('t', 'expense_category_id'),
            'categories' => $b->expenseCategories()->orderBy('name_en')->get(),
            'branches' => $b->branches()->where('is_active', true)->get(),
            'canManage' => $this->can('expenses.manage'),
        ]);
    }
}
