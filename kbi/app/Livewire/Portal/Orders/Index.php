<?php

namespace App\Livewire\Portal\Orders;

use App\Enums\OrderStatus;
use App\Livewire\Concerns\InteractsWithBusiness;
use App\Models\Order;
use App\Services\OrderService;
use Illuminate\Validation\ValidationException;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Title;
use Livewire\Attributes\Url;
use Livewire\Component;
use Livewire\WithPagination;

#[Layout('components.layouts.portal')]
#[Title('Orders')]
class Index extends Component
{
    use InteractsWithBusiness, WithPagination;

    protected string $permission = 'orders.view';

    #[Url(except: 'open')]
    public string $status = 'open';

    #[Url(except: '')]
    public string $channel = '';

    #[Url(except: '')]
    public string $branch = '';

    #[Url(except: '')]
    public string $table = '';

    #[Url(except: '')]
    public string $date = '';

    public function updating($f): void
    {
        $this->resetPage();
    }

    public function move(int $id, string $to, OrderService $orders): void
    {
        $this->authorizeTo('orders.manage');
        $order = Order::query()->findOrFail($id);
        abort_unless($this->membership()->canAccessBranch($order->branch_id), 403);
        try {
            $orders->transition($order, OrderStatus::from($to), auth()->user());
            $this->toast(__('Order :n updated.', ['n' => $order->displayNumber()]));
        } catch (ValidationException $e) {
            $this->toast(collect($e->errors())->flatten()->first(), 'error');
        }
    }

    public function render()
    {
        $branchIds = $this->branchIds();
        $q = Order::query()->with(['table', 'branch'])->withCount('items')
            ->when($branchIds, fn ($q) => $q->whereIn('branch_id', $branchIds))
            ->when($this->status === 'open', fn ($q) => $q->whereIn('status', ['new', 'accepted', 'preparing', 'ready', 'served']))
            ->when(in_array($this->status, array_column(OrderStatus::cases(), 'value'), true), fn ($q) => $q->where('status', $this->status))
            ->when(in_array($this->channel, OrderService::CHANNELS, true), fn ($q) => $q->where('channel', $this->channel))
            ->when($this->branch !== '', fn ($q) => $q->where('branch_id', (int) $this->branch))
            ->when($this->table !== '', fn ($q) => $q->where('dining_table_id', (int) $this->table))
            ->when($this->date !== '' && strtotime($this->date), fn ($q) => $q->whereDate('created_at', $this->date))
            ->latest('id');

        $b = $this->business();

        return view('livewire.portal.orders.index', [
            'orders' => $q->paginate(30),
            'counts' => Order::query()->when($branchIds, fn ($q) => $q->whereIn('branch_id', $branchIds))
                ->whereIn('status', ['new', 'accepted', 'preparing', 'ready'])->selectRaw('status, COUNT(*) c')->groupBy('status')->pluck('c', 'status'),
            'branches' => $b->branches()->when($branchIds, fn ($q) => $q->whereIn('id', $branchIds))->get(),
            'tables' => $b->hasCapability('tables') ? $b->tables()->orderBy('name')->get() : collect(),
            'canManage' => $this->can('orders.manage'),
        ]);
    }
}
