<?php

namespace App\Services\Telegram;

use App\Enums\OrderStatus;
use App\Models\Membership;
use App\Models\Order;
use App\Models\TelegramAccount;

/**
 * Formats and delivers clean, minimalist Telegram order receipts to connected
 * business owners/managers via the KBI Official Bot, with simple single-step
 * confirmation & completion buttons adapted to business/fulfillment type.
 */
class OrderReceiptNotifier
{
    public function __construct(private TelegramApiClient $api) {}

    public function sendToOwners(Order $order): void
    {
        $token = (string) config('services.telegram.bot_token');
        if ($token === '') {
            return;
        }

        $order = $order->fresh([
            'business.type',
            'items' => fn ($q) => $q->withoutGlobalScopes()->with('modifiers'),
            'table' => fn ($q) => $q->withoutGlobalScopes(),
        ]);

        if (! $order || ! $order->business) {
            return;
        }

        $userIds = Membership::query()
            ->where('business_id', $order->business_id)
            ->where('status', 'active')
            ->whereIn('role', ['owner', 'manager'])
            ->pluck('user_id');

        if ($userIds->isEmpty()) {
            return;
        }

        $accounts = TelegramAccount::query()
            ->whereIn('user_id', $userIds)
            ->get();

        foreach ($accounts as $account) {
            $locale = $account->preferredLocale();
            $text = $this->formatReceipt($order, $locale);
            $keyboard = $this->receiptKeyboard($order, $locale);
            $extra = $keyboard ? ['reply_markup' => $keyboard] : [];

            $this->api->sendMessage($token, (int) $account->chat_id, $text, $extra);
        }
    }

    public function formatReceipt(Order $order, string $locale = 'en'): string
    {
        $order->loadMissing([
            'business.type',
            'items' => fn ($q) => $q->withoutGlobalScopes()->with('modifiers'),
        ]);

        $business = $order->business;
        $bizName = ($locale === 'km' && $business->name_km) ? $business->name_km : $business->name;
        $statusText = $this->ownerStatusBadge($order, $locale);

        $lines = [
            '<b>'.($locale === 'km' ? 'ការកុម្ម៉ង់ ' : 'Order ').e($order->displayNumber()).'</b> · '.$statusText,
            e($bizName),
            '',
        ];

        foreach ($order->items as $item) {
            $name = ($locale === 'km' && $item->name_km) ? $item->name_km : $item->name_en;
            if ($item->variant_name) {
                $name .= ' · '.$item->variant_name;
            }
            $mods = $item->modifiers
                ->map(fn ($m) => ($locale === 'km' && $m->option_name_km) ? $m->option_name_km : $m->option_name_en)
                ->implode(', ');
            $line = "{$item->quantity}× ".e($name).($mods !== '' ? ' ('.e($mods).')' : '').' — '.e(money($item->line_total_minor, $order->currency));
            $lines[] = $line;
            if ($item->note) {
                $lines[] = '   <i>“'.e($item->note).'”</i>';
            }
        }

        $lines[] = '';
        $lines[] = '<b>'.($locale === 'km' ? 'សរុប៖ ' : 'Total: ').e(money($order->total_minor, $order->currency)).'</b>';

        $fulfillmentLabel = $this->fulfillmentLabel($order->fulfillment, $locale);
        $meta = array_filter([
            $fulfillmentLabel,
            $order->customer_name,
            $order->customer_phone,
        ]);
        if ($meta) {
            $lines[] = e(implode(' · ', $meta));
        }

        if ($order->fulfillment === 'delivery' && $order->delivery_address) {
            $lines[] = ($locale === 'km' ? 'អាសយដ្ឋាន៖ ' : 'Address: ').e($order->delivery_address);
        }

        if ($order->note) {
            $lines[] = ($locale === 'km' ? 'កំណត់សម្គាល់៖ ' : 'Note: ').e($order->note);
        }

        return implode("\n", $lines);
    }

    /**
     * Minimal, non-messy next-step button(s) adapted to order fulfillment & business type.
     *
     * @return array{inline_keyboard: list<list<array<string, string>>>}|null
     */
    public function receiptKeyboard(Order $order, string $locale = 'en'): ?array
    {
        $order->loadMissing('business.type');
        $status = $order->status;
        $isDelivery = $order->fulfillment === 'delivery';
        $hasKitchen = $order->business->hasCapability('kitchen');

        if ($status === OrderStatus::New) {
            return ['inline_keyboard' => [[
                ['text' => $locale === 'km' ? '✓ បញ្ជាក់ការកុម្ម៉ង់' : '✓ Confirm Order', 'callback_data' => 'ord:accept:'.$order->id],
                ['text' => $locale === 'km' ? 'បដិសេធ' : 'Decline', 'callback_data' => 'ord:reject:'.$order->id],
            ]]];
        }

        if ($status === OrderStatus::Accepted || $status === OrderStatus::Preparing) {
            if ($isDelivery) {
                return ['inline_keyboard' => [[
                    ['text' => $locale === 'km' ? 'កំពុងដឹកជញ្ជូន' : 'Out for Delivery', 'callback_data' => 'ord:ready:'.$order->id],
                ]]];
            }
            if ($hasKitchen) {
                return ['inline_keyboard' => [[
                    ['text' => $locale === 'km' ? 'រួចរាល់សម្រាប់មកយក' : 'Ready for Pickup', 'callback_data' => 'ord:ready:'.$order->id],
                ]]];
            }

            return ['inline_keyboard' => [[
                ['text' => $locale === 'km' ? '✓ បានបញ្ចប់' : '✓ Mark Completed', 'callback_data' => 'ord:complete:'.$order->id],
            ]]];
        }

        if ($status === OrderStatus::Ready || $status === OrderStatus::Served) {
            $label = $isDelivery
                ? ($locale === 'km' ? '✓ បានដឹកជញ្ជូនរួច' : '✓ Mark Delivered')
                : ($locale === 'km' ? '✓ បានបញ្ចប់' : '✓ Mark Completed');

            return ['inline_keyboard' => [[
                ['text' => $label, 'callback_data' => 'ord:complete:'.$order->id],
            ]]];
        }

        return null;
    }

    private function ownerStatusBadge(Order $order, string $locale): string
    {
        $isDelivery = $order->fulfillment === 'delivery';

        return match ($order->status) {
            OrderStatus::New => $locale === 'km' ? 'ថ្មី' : 'New',
            OrderStatus::Accepted, OrderStatus::Preparing => $locale === 'km' ? 'បានបញ្ជាក់' : 'Confirmed',
            OrderStatus::Ready, OrderStatus::Served => $isDelivery
                ? ($locale === 'km' ? 'កំពុងដឹកជញ្ជូន' : 'Out for delivery')
                : ($locale === 'km' ? 'រួចរាល់' : 'Ready'),
            OrderStatus::Completed => $isDelivery
                ? ($locale === 'km' ? '✓ បានដឹកជញ្ជូន' : '✓ Delivered')
                : ($locale === 'km' ? '✓ បានបញ្ចប់' : '✓ Completed'),
            OrderStatus::Rejected => $locale === 'km' ? 'បានបដិសេធ' : 'Declined',
            OrderStatus::Cancelled => $locale === 'km' ? 'បានបោះបង់' : 'Cancelled',
        };
    }

    private function fulfillmentLabel(string $fulfillment, string $locale): string
    {
        return match ($fulfillment) {
            'delivery' => $locale === 'km' ? 'ដឹកជញ្ជូន' : 'Delivery',
            'pickup' => $locale === 'km' ? 'មកយកនៅហាង' : 'Pickup',
            'takeaway' => $locale === 'km' ? 'ខ្ចប់ទៅ' : 'Takeaway',
            default => $fulfillment,
        };
    }
}
