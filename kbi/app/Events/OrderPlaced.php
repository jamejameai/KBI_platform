<?php

namespace App\Events;

use App\Models\Order;
use Illuminate\Broadcasting\InteractsWithSockets;
use Illuminate\Broadcasting\PrivateChannel;
use Illuminate\Contracts\Broadcasting\ShouldBroadcast;
use Illuminate\Contracts\Events\ShouldDispatchAfterCommit;
use Illuminate\Foundation\Events\Dispatchable;
use Illuminate\Queue\SerializesModels;

/**
 * Fired after the order row is committed. The broadcast is only a nudge for
 * live screens — the database row is the source of truth, and screens also
 * re-query on reconnect/poll.
 */
class OrderPlaced implements ShouldBroadcast, ShouldDispatchAfterCommit
{
    use Dispatchable, InteractsWithSockets, SerializesModels;

    public function __construct(public Order $order) {}

    public function broadcastOn(): array
    {
        return [new PrivateChannel('business.'.$this->order->business_id.'.orders')];
    }

    public function broadcastAs(): string
    {
        return 'order.placed';
    }

    /** No customer details in the payload. */
    public function broadcastWith(): array
    {
        return ['id' => $this->order->id, 'number' => $this->order->number, 'status' => $this->order->status->value, 'channel' => $this->order->channel];
    }
}
