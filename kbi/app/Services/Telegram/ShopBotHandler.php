<?php

namespace App\Services\Telegram;

use App\Models\Business;
use App\Models\TelegramMiniApp;
use App\Services\EntitlementService;

/**
 * Handles updates for a business owner's own connected @BotFather bot.
 */
class ShopBotHandler
{
    public function __construct(
        private TelegramApiClient $api,
        private EntitlementService $entitlements,
    ) {}

    /** @param array<string, mixed> $update */
    public function handle(Business $business, TelegramMiniApp $miniApp, array $update): void
    {
        if (! $miniApp->hasCustomBot()) {
            return;
        }

        $message = $update['message'] ?? null;
        if (! is_array($message)) {
            return;
        }
        $chat = $message['chat'] ?? null;
        if (! is_array($chat) || ($chat['type'] ?? '') !== 'private') {
            return;
        }

        $chatId = (int) $chat['id'];
        $token = (string) $miniApp->custom_bot_token;
        $locale = $business->default_locale ?: 'km';

        if (! $business->isActive() || ! $miniApp->is_enabled || ! $this->entitlements->allows($business, 'telegram_mini_app')) {
            $closed = $locale === 'km'
                ? 'សុំទោស! ហាងនេះមិនទាន់បើកទទួលការកុម្ម៉ង់ពេលនេះទេ។'
                : 'Sorry, this shop is not accepting orders right now.';
            $this->api->sendMessage($token, $chatId, $closed);

            return;
        }

        $title = $locale === 'km' && $business->name_km ? $business->name_km : $business->name;
        $customWelcome = $miniApp->welcomeMessage($locale);
        $body = $customWelcome !== null
            ? '<b>'.e($title)."</b>\n\n".e($customWelcome)
            : ($locale === 'km'
                ? 'សូមស្វាគមន៍មកកាន់ <b>'.e($title)."</b>!\nចុចប៊ូតុងខាងក្រោម ដើម្បីមើលផលិតផល និងកុម្ម៉ង់ទិញ។"
                : 'Welcome to <b>'.e($title)."</b>!\nTap below to browse our products and place your order.");

        $shopUrl = route('telegram.shop', $business->slug);
        $extra = [];
        if (str_starts_with($shopUrl, 'https://')) {
            $extra['reply_markup'] = [
                'inline_keyboard' => [[
                    ['text' => '🛍 '.$miniApp->buttonText($locale), 'web_app' => ['url' => $shopUrl]],
                ]],
            ];
        } else {
            $body .= "\n\n".e($shopUrl);
        }

        $this->api->sendMessage($token, $chatId, $body, $extra);
    }
}
