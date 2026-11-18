<?php

namespace App\Notifications;

use App\Models\Order;
use Illuminate\Notifications\Notification;

class NewOrderNotification extends Notification
{
    public function __construct(private Order $order) {}

    public function via(object $notifiable): array
    {
        return ['database'];
    }

    public function toArray(object $notifiable): array
    {
        return [
            'business_id' => $this->order->business_id,
            'order_id' => $this->order->id,
            'number' => $this->order->displayNumber(),
            'channel' => $this->order->channel,
            'total' => money($this->order->total_minor, $this->order->currency),
        ];
    }
}
