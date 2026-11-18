<?php

namespace App\Services;

use App\Models\Business;
use App\Models\Order;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

/**
 * Per-business Telegram notifications. Each business stores its own bot
 * token (encrypted) and chat id — nothing is shared between merchants.
 */
class TelegramNotifier
{
    public function isConfigured(Business $b): bool
    {
        return $b->notify_telegram_orders && $b->telegram_bot_token && $b->telegram_chat_id;
    }

    public function send(Business $b, string $text): bool
    {
        if (! $b->telegram_bot_token || ! $b->telegram_chat_id) {
            return false;
        }
        try {
            $res = Http::timeout(8)->asForm()->post(
                'https://api.telegram.org/bot'.$b->telegram_bot_token.'/sendMessage',
                ['chat_id' => $b->telegram_chat_id, 'text' => $text, 'disable_web_page_preview' => 'true']
            );
            if (! $res->successful()) {
                Log::warning('telegram.send_failed', ['business_id' => $b->id, 'status' => $res->status()]);
            }

            return $res->successful();
        } catch (\Throwable $e) {
            Log::warning('telegram.send_error', ['business_id' => $b->id, 'error' => class_basename($e)]);

            return false;
        }
    }

    public function orderMessage(Order $order): string
    {
        $lines = ["New order {$order->displayNumber()} · ".strtoupper($order->channel)];
        if ($order->table) {
            $lines[] = 'Table: '.$order->table->name;
        }
        foreach ($order->items as $i) {
            $mods = $i->modifiers->map->option_name_en->implode(', ');
            $lines[] = "{$i->quantity} × {$i->name_en}".($mods ? " ({$mods})" : '');
        }
        $lines[] = 'Total: '.money($order->total_minor, $order->currency);

        return implode("\n", $lines);
    }
}
