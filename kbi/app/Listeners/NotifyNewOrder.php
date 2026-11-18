<?php

namespace App\Listeners;

use App\Events\OrderPlaced;
use App\Models\Membership;
use App\Notifications\NewOrderNotification;
use App\Services\TelegramNotifier;
use Illuminate\Contracts\Queue\ShouldQueue;

class NotifyNewOrder implements ShouldQueue
{
    public int $tries = 3;

    public function __construct(private TelegramNotifier $telegram) {}

    public function handle(OrderPlaced $event): void
    {
        $order = $event->order->fresh(['items.modifiers', 'table', 'business']);
        if (! $order || $order->channel === 'pos') {
            return; // staff created it themselves
        }
        $b = $order->business;
        if ($this->telegram->isConfigured($b)) {
            $this->telegram->send($b, $this->telegram->orderMessage($order));
        }
        Membership::query()->where('business_id', $b->id)->where('status', 'active')
            ->whereIn('role', ['owner', 'manager'])->with('user')->get()
            ->each(fn ($m) => $m->user?->notify(new NewOrderNotification($order)));
    }
}
