<?php

namespace App\Livewire\Portal\Customers;

use App\Livewire\Concerns\InteractsWithBusiness;
use App\Models\Customer;
use Illuminate\Support\Facades\DB;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Title;
use Livewire\Attributes\Url;
use Livewire\Component;
use Livewire\WithPagination;

#[Layout('components.layouts.portal')]
#[Title('Customers')]
class Index extends Component
{
    use InteractsWithBusiness, WithPagination;

    protected string $permission = 'customers.view';

    #[Url(except: '')]
    public string $search = '';

    public bool $showForm = false;

    public array $form = ['name' => '', 'phone' => '', 'email' => '', 'address' => '', 'note' => ''];

    public function updatingSearch(): void
    {
        $this->resetPage();
    }

    public function save()
    {
        $this->authorizeTo('customers.manage');
        $data = $this->validate(['form.name' => ['required', 'string', 'max:120'], 'form.phone' => ['nullable', 'string', 'max:32'],
            'form.email' => ['nullable', 'email', 'max:190'], 'form.address' => ['nullable', 'string', 'max:250'], 'form.note' => ['nullable', 'string', 'max:1000']])['form'];
        $c = $this->business()->customers()->create($data);
        $this->reset('showForm', 'form');

        return $this->redirectRoute('app.customers.show', $c, navigate: true);
    }

    public function render()
    {
        $s = trim($this->search);
        $like = '%'.str_replace(['%', '_'], ['\%', '\_'], $s).'%';

        return view('livewire.portal.customers.index', [
            'customers' => Customer::query()
                ->when($s !== '', fn ($q) => $q->where(fn ($q) => $q->where('name', 'like', $like)->orWhere('phone', 'like', $like)))
                ->withSum(['debts as owed' => fn ($q) => $q->where('status', 'open')], DB::raw('amount_minor - paid_minor'))
                ->withCount(['orders' => fn ($q) => $q->where('status', 'completed')])
                ->orderBy('name')->paginate(30),
            'canManage' => $this->can('customers.manage'),
        ]);
    }
}
