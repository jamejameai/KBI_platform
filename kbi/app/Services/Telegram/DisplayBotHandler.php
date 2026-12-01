<?php

namespace App\Services\Telegram;

use App\Models\Business;
use App\Models\TelegramDisplaySession;
use App\Services\EntitlementService;
use Illuminate\Support\Str;

/**
 * Handles updates on the dedicated Customer Mini App Display Bot.
 * Strictly for shoppers: opens individual shop Mini Apps via `/start shop_<slug>`
 * or lists live shops cleanly when a customer sends `/start` directly.
 *
 * Tracks the latest sent message per chat so restarting an ephemeral tunnel
 * (`./host.sh`) automatically updates existing inline WebApp buttons in place.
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

    /**
     * Silently update recently sent Display Bot messages in place with fresh
     * WebApp URLs after APP_URL changes (e.g. Cloudflare quick tunnel restart).
     */
    public function refreshRecentSessions(): int
    {
        $token = (string) config('services.telegram_display.bot_token');
        if ($token === '') {
            return 0;
        }

        $sessions = TelegramDisplaySession::query()
            ->where('updated_at', '>=', now()->subDays(14))
            ->orderByDesc('updated_at')
            ->limit(50)
            ->get();

        $updated = 0;
        foreach ($sessions as $session) {
            $built = $session->slug
                ? $this->buildShopCardPayload($session->slug, $session->locale)
                : $this->buildDirectoryPayload($session->locale);

            $res = $this->api->editMessageText(
                $token,
                (int) $session->chat_id,
                (int) $session->message_id,
                $built['text'],
                $built['extra'],
            );
            if ($res['ok'] ?? false) {
                $updated++;
            }
        }

        return $updated;
    }

    private function sendShopCard(string $token, int $chatId, string $slug, string $locale): void
    {
        $built = $this->buildShopCardPayload($slug, $locale);
        $res = $this->api->sendMessage($token, $chatId, $built['text'], $built['extra']);

        $messageId = isset($res['result']['message_id']) ? (int) $res['result']['message_id'] : null;
        if ($messageId && $built['trackable']) {
            TelegramDisplaySession::query()->updateOrCreate(
                ['chat_id' => $chatId],
                ['message_id' => $messageId, 'slug' => $slug, 'locale' => $locale],
            );
        }
    }

    private function sendShopDirectory(string $token, int $chatId, string $locale): void
    {
        $built = $this->buildDirectoryPayload($locale);
        $res = $this->api->sendMessage($token, $chatId, $built['text'], $built['extra']);

        $messageId = isset($res['result']['message_id']) ? (int) $res['result']['message_id'] : null;
        if ($messageId) {
            TelegramDisplaySession::query()->updateOrCreate(
                ['chat_id' => $chatId],
                ['message_id' => $messageId, 'slug' => null, 'locale' => $locale],
            );
        }
    }

    /** @return array{text: string, extra: array<string, mixed>, trackable: bool} */
    private function buildShopCardPayload(string $slug, string $locale): array
    {
        $business = Business::query()
            ->where('slug', $slug)
            ->where('status', 'active')
            ->with(['telegramMiniApp' => fn ($q) => $q->withoutGlobalScopes()])
            ->first();

        $miniApp = $business?->telegramMiniApp;
        if (! $business || ! $miniApp || ! $miniApp->is_enabled || ! $this->entitlements->allows($business, 'telegram_mini_app')) {
            return [
                'text' => $locale === 'km' ? 'ហាងនេះមិនទាន់បើកលក់ពេលនេះទេ។' : 'This shop is not open right now.',
                'extra' => [],
                'trackable' => false,
            ];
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

        return [
            'text' => implode("\n", $lines),
            'extra' => $extra,
            'trackable' => true,
        ];
    }

    /** @return array{text: string, extra: array<string, mixed>} */
    private function buildDirectoryPayload(string $locale): array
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
            return [
                'text' => $locale === 'km'
                    ? "<b>KBI Shops</b>\n\nបើកតំណហាង ឬស្កេនកូដ QR ពីហាង ដើម្បីចាប់ផ្តើមទិញទំនិញ។"
                    : "<b>KBI Shops</b>\n\nOpen a shop link or scan a shop QR code to start shopping.",
                'extra' => [],
            ];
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

        return [
            'text' => $text,
            'extra' => $rows ? ['reply_markup' => ['inline_keyboard' => $rows]] : [],
        ];
    }
}
