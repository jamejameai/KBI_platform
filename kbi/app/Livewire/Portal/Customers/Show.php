<?php

namespace App\Livewire\Portal\Customers;

use App\Livewire\Concerns\InteractsWithBusiness;
use App\Models\Customer;
use App\Models\DebtPayment;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Locked;
use Livewire\Component;

#[Layout('components.layouts.portal')]
class Show extends Component
{
    use InteractsWithBusiness;

    protected string $permission = 'customers.view';

    #[Locked]
    public int $customerId;

    public array $form = [];

    public bool $editing = false;

    public function mount(string $customer): void
    {
        $c = Customer::query()->findOrFail($customer);
        $this->customerId = $c->id;
        $this->form = array_map(fn ($v) => (string) $v, $c->only(['name', 'phone', 'email', 'address', 'note']));
    }

    public function save(): void
    {
        $this->authorizeTo('customers.manage');
        $data = $this->validate(['form.name' => ['required', 'string', 'max:120'], 'form.phone' => ['nullable', 'string', 'max:32'],
            'form.email' => ['nullable', 'email', 'max:190'], 'form.address' => ['nullable', 'string', 'max:250'], 'form.note' => ['nullable', 'string', 'max:1000']])['form'];
        Customer::query()->findOrFail($this->customerId)->update($data);
        $this->editing = false;
        $this->toast(__('Customer saved.'));
    }

    public function archive()
    {
        $this->authorizeTo('customers.manage');
        Customer::query()->findOrFail($this->customerId)->delete(); // soft delete; orders & debts keep their history
        session()->flash('toast', __('Customer archived.'));

        return $this->redirectRoute('app.customers', navigate: true);
    }

    public function render()
    {
        $c = Customer::query()->findOrFail($this->customerId);
        $debts = $c->debts()->with('payments')->latest('id')->get();

        return view('livewire.portal.customers.show', [
            'c' => $c,
            'orders' => $c->orders()->latest('id')->limit(20)->get(),
            'spent' => (int) $c->orders()->where('status', 'completed')->sum('total_minor'),
            'debts' => $debts,
            'owed' => $debts->where('status', 'open')->sum(fn ($d) => $d->remainingMinor()),
            'payments' => DebtPayment::query()->whereIn('customer_debt_id', $debts->pluck('id'))->latest('paid_at')->limit(20)->get(),
        ])->title($c->name);
    }
}
