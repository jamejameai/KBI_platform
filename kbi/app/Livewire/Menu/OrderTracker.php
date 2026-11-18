<?php

namespace App\Livewire\Menu;

use App\Models\Order;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Locked;
use Livewire\Component;

/** Customer-facing order status, addressed by an unguessable tracking token. */
#[Layout('components.layouts.menu')]
class OrderTracker extends Component
{
    #[Locked]
    public string $token;

    public function mount(string $token): void
    {
        $this->token = $token;
        abort_unless(Order::withoutGlobalScopes()->where('tracking_token', $token)->exists(), 404);
    }

    public function render()
    {
        $o = Order::withoutGlobalScopes()->where('tracking_token', $this->token)
            ->with(['items' => fn ($q) => $q->withoutGlobalScopes()->with('modifiers'), 'business', 'table' => fn ($q) => $q->withoutGlobalScopes()])->firstOrFail();
        if (! session()->has('locale')) {
            app()->setLocale($o->business->default_locale ?: 'km');
        }

        return view('livewire.menu.order-tracker', [
            'o' => $o,
            'b' => $o->business,
            'tracking' => $o->business->order_tracking_enabled,
        ])->title(__('Order').' '.$o->displayNumber());
    }
}
