<?php

namespace App\Services\Telegram;

use App\Models\Business;
use App\Services\EntitlementService;
use Illuminate\Support\Str;

/**
 * Handles updates on the dedicated Customer Mini App Display Bot.
 * Strictly for shoppers: opens individual shop Mini Apps via `/start shop_<slug>`
 * or lists live shops cleanly when a customer sends `/start` directly.
 */
class DisplayBotHandler
{
    public function __construct(
        private TelegramApiClient $api,
        private EntitlementService $entitlements,
    ) {}

    /** @param array<string, mixed> $update */
    public function handle(array $update): void
    {
        $token = (string) config('services.telegram_display.bot_token');
        if ($token === '') {
            return;
        }

        $message = $update['message'] ?? null;
        if (! is_array($message)) {
            return;
        }

        $chat = $message['chat'] ?? null;
        $from = $message['from'] ?? [];
        if (! is_array($chat) || ($chat['type'] ?? '') !== 'private') {
            return;
        }

        $chatId = (int) $chat['id'];
        $langCode = strtolower((string) ($from['language_code'] ?? 'km'));
        $locale = str_starts_with($langCode, 'en') ? 'en' : 'km';
        $text = trim((string) ($message['text'] ?? ''));

        if (str_starts_with($text, '/start')) {
            $payload = trim(Str::after($text, '/start'));
            if (str_starts_with($payload, 'shop_')) {
                $this->sendShopCard($token, $chatId, trim(Str::after($payload, 'shop_')), $locale);

                return;
            }
        }

        $this->sendShopDirectory($token, $chatId, $locale);
    }

    private function sendShopCard(string $token, int $chatId, string $slug, string $locale): void
    {
        $business = Business::query()
            ->where('slug', $slug)
            ->where('status', 'active')
            ->with(['telegramMiniApp' => fn ($q) => $q->withoutGlobalScopes()])
            ->first();

        $miniApp = $business?->telegramMiniApp;
        if (! $business || ! $miniApp || ! $miniApp->is_enabled || ! $this->entitlements->allows($business, 'telegram_mini_app')) {
            $msg = $locale === 'km'
                ? 'ហាងនេះមិនទាន់បើកលក់ពេលនេះទេ។'
                : 'This shop is not open right now.';
            $this->api->sendMessage($token, $chatId, $msg);

            return;
        }

        $shopLocale = $business->default_locale ?: $locale;
        $title = $shopLocale === 'km' && $business->name_km ? $business->name_km : $business->name;
        $welcome = $miniApp->welcomeMessage($shopLocale);

        $lines = ['<b>'.e($title).'</b>'];
        if ($welcome !== null) {
            $lines[] = e($welcome);
        } elseif ($business->address) {
            $lines[] = e($business->address);
        }

        $shopUrl = route('telegram.shop', $business->slug);
        $extra = [];
        if (str_starts_with($shopUrl, 'https://')) {
            $extra['reply_markup'] = [
                'inline_keyboard' => [[
                    ['text' => $miniApp->buttonText($shopLocale), 'web_app' => ['url' => $shopUrl]],
                ]],
            ];
        } else {
            $lines[] = e($shopUrl);
        }

        $this->api->sendMessage($token, $chatId, implode("\n", $lines), $extra);
    }

    private function sendShopDirectory(string $token, int $chatId, string $locale): void
    {
        $shops = Business::query()
            ->where('status', 'active')
            ->whereHas('telegramMiniApp', fn ($q) => $q->withoutGlobalScopes()->where('is_enabled', true))
            ->with(['telegramMiniApp' => fn ($q) => $q->withoutGlobalScopes()])
            ->orderByDesc('updated_at')
            ->limit(10)
            ->get()
            ->filter(fn (Business $b) => $this->entitlements->allows($b, 'telegram_mini_app'))
            ->values();

        if ($shops->isEmpty()) {
            $empty = $locale === 'km'
                ? "<b>KBI Shops</b>\n\nបើកតំណហាង ឬស្កេនកូដ QR ពីហាង ដើម្បីចាប់ផ្តើមទិញទំនិញ។"
                : "<b>KBI Shops</b>\n\nOpen a shop link or scan a shop QR code to start shopping.";
            $this->api->sendMessage($token, $chatId, $empty);

            return;
        }

        $text = $locale === 'km'
            ? "<b>KBI Shops</b>\nជ្រើសរើសហាងខាងក្រោមដើម្បីមើលផលិតផល និងកុម្ម៉ង់៖"
            : "<b>KBI Shops</b>\nChoose a shop below to browse and order:";

        $rows = [];
        foreach ($shops as $b) {
            $shopUrl = route('telegram.shop', $b->slug);
            $label = ($locale === 'km' && $b->name_km) ? $b->name_km : $b->name;
            if (str_starts_with($shopUrl, 'https://')) {
                $rows[] = [['text' => $label, 'web_app' => ['url' => $shopUrl]]];
            } else {
                $text .= "\n• ".e($label).' — '.e($shopUrl);
            }
        }

        $extra = $rows ? ['reply_markup' => ['inline_keyboard' => $rows]] : [];
        $this->api->sendMessage($token, $chatId, $text, $extra);
    }
}
