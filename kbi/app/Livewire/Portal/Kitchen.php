<?php

namespace App\Livewire\Portal;

use App\Enums\OrderStatus;
use App\Livewire\Concerns\InteractsWithBusiness;
use App\Models\Order;
use App\Services\EntitlementService;
use App\Services\OrderService;
use Illuminate\Validation\ValidationException;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Title;
use Livewire\Component;

/**
 * Kitchen display. The queue is always read from the database: realtime
 * events only trigger a refresh, and a 10s poll recovers anything missed
 * while the tablet was offline.
 */
#[Layout('components.layouts.portal')]
#[Title('Kitchen')]
class Kitchen extends Component
{
    use InteractsWithBusiness;

    protected string $permission = 'kitchen.view';

    public function mount(): void
    {
        abort_unless(app(EntitlementService::class)->allows($this->business(), 'kitchen_display'), 402, __('The kitchen display is not included in your plan.'));
    }

    public function move(int $id, string $to, OrderService $orders): void
    {
        abort_unless($this->can('orders.manage') || $this->can('kitchen.view'), 403);
        $target = OrderStatus::from($to);
        // Kitchen staff may progress orders but only managers/cashiers can reject or cancel.
        if (in_array($target, [OrderStatus::Rejected, OrderStatus::Cancelled, OrderStatus::Completed], true)) {
            $this->authorizeTo('orders.manage');
        }
        $order = Order::query()->findOrFail($id);
        abort_unless($this->membership()->canAccessBranch($order->branch_id), 403);
        try {
            $orders->transition($order, $target, auth()->user());
        } catch (ValidationException $e) {
            $this->toast(collect($e->errors())->flatten()->first(), 'error');
        }
    }

    public function render()
    {
        $branchIds = $this->branchIds();
        $orders = Order::query()->with(['items.modifiers', 'table'])
            ->when($branchIds, fn ($q) => $q->whereIn('branch_id', $branchIds))
            ->whereIn('status', array_map(fn ($s) => $s->value, OrderStatus::kitchen()))
            ->orderBy('created_at')->limit(80)->get();

        return view('livewire.portal.kitchen', [
            'columns' => [
                'new' => $orders->filter(fn ($o) => $o->status === OrderStatus::New),
                'preparing' => $orders->filter(fn ($o) => in_array($o->status, [OrderStatus::Accepted, OrderStatus::Preparing], true)),
                'ready' => $orders->filter(fn ($o) => $o->status === OrderStatus::Ready),
            ],
            'ids' => $orders->where('status', OrderStatus::New)->pluck('id')->values(),
            'channel' => 'business.'.$this->business()->id.'.orders',
            'canManage' => $this->can('orders.manage'),
        ]);
    }
}
