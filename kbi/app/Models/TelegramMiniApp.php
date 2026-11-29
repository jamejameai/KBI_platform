<?php

namespace App\Models;

class TelegramMiniApp extends TenantModel
{
    protected $guarded = ['id', 'business_id', 'custom_bot_token', 'custom_bot_id', 'webhook_secret'];

    protected $hidden = ['custom_bot_token', 'webhook_secret'];

    protected $attributes = [
        'is_enabled' => false,
        'mode' => 'shared',
        'show_all_products' => false,
        'pickup_enabled' => true,
        'delivery_enabled' => false,
        'takeaway_enabled' => true,
        'button_text_en' => 'Open Shop',
        'button_text_km' => 'បើកហាង',
    ];

    protected function casts(): array
    {
        return [
            'is_enabled' => 'boolean',
            'show_all_products' => 'boolean',
            'pickup_enabled' => 'boolean',
            'delivery_enabled' => 'boolean',
            'takeaway_enabled' => 'boolean',
            'custom_bot_token' => 'encrypted',
            'custom_bot_id' => 'integer',
            'webhook_registered_at' => 'datetime',
            'published_at' => 'datetime',
        ];
    }

    public function hasCustomBot(): bool
    {
        return $this->mode === 'custom_bot' && (bool) $this->custom_bot_token && (bool) $this->custom_bot_username;
    }

    public function enabledFulfillments(): array
    {
        return array_keys(array_filter([
            'pickup' => $this->pickup_enabled,
            'delivery' => $this->delivery_enabled,
            'takeaway' => $this->takeaway_enabled,
        ]));
    }

    public function buttonText(?string $locale = null): string
    {
        $locale ??= app()->getLocale();
        $km = trim((string) $this->button_text_km);
        $en = trim((string) $this->button_text_en);

        return $locale === 'km' ? ($km ?: ($en ?: 'បើកហាង')) : ($en ?: ($km ?: 'Open Shop'));
    }

    public function welcomeMessage(?string $locale = null): ?string
    {
        $locale ??= app()->getLocale();
        $km = trim((string) $this->welcome_message_km);
        $en = trim((string) $this->welcome_message_en);

        if ($locale === 'km') {
            return $km !== '' ? $km : ($en !== '' ? $en : null);
        }

        return $en !== '' ? $en : ($km !== '' ? $km : null);
    }

    /** Resolve the public storefront host bot username (prefers Display Bot, falls back to Main Bot). */
    public static function hostBotUsername(): string
    {
        $display = (string) config('services.telegram_display.bot_username');

        return $display !== '' ? $display : (string) config('services.telegram.bot_username');
    }

    /** Resolve the optional Mini App short name on the public storefront host bot. */
    public static function hostMiniAppShortName(): string
    {
        $display = (string) config('services.telegram_display.bot_username');
        if ($display !== '') {
            return (string) config('services.telegram_display.mini_app_short_name');
        }

        return (string) config('services.telegram.mini_app_short_name');
    }

    /**
     * Direct Telegram Mini App URL that opens the shop Mini App immediately on click
     * (no bot chat welcome screen, no extra tap).
     *
     * Supports both:
     *  - Named Mini App (`/newapp` short name): https://t.me/<bot>/<short>?startapp=shop_<slug>
     *  - Main Mini App (`Configure Mini App`):  https://t.me/<bot>?startapp=shop_<slug>
     */
    public function directMiniAppUrl(?Business $business = null): ?string
    {
        $bot = self::hostBotUsername();
        $slug = ($business ?? $this->business)?->slug;
        if ($bot === '' || ! $slug) {
            return null;
        }

        $short = self::hostMiniAppShortName();
        if ($short !== '') {
            return "https://t.me/{$bot}/{$short}?startapp=shop_{$slug}";
        }

        if ((bool) config('services.telegram_display.direct_link', false)) {
            return "https://t.me/{$bot}?startapp=shop_{$slug}";
        }

        return null;
    }

    /** Universal Customer Display Bot deep link that always works without /newapp setup. */
    public function sharedBotLink(?Business $business = null): ?string
    {
        $bot = self::hostBotUsername();
        $slug = ($business ?? $this->business)?->slug;
        if ($bot === '' || ! $slug) {
            return null;
        }

        return "https://t.me/{$bot}?start=shop_{$slug}";
    }

    /** Link to the business owner's own white-label bot, if connected. */
    public function customBotLink(): ?string
    {
        if (! $this->hasCustomBot()) {
            return null;
        }

        return 'https://t.me/'.ltrim((string) $this->custom_bot_username, '@');
    }

    /** Primary Telegram link to share with customers (prefers custom bot, then direct Mini App, then shared bot link). */
    public function primaryShareUrl(?Business $business = null): string
    {
        $b = $business ?? $this->business;

        return $this->customBotLink()
            ?? $this->directMiniAppUrl($b)
            ?? $this->sharedBotLink($b)
            ?? route('telegram.shop', $b->slug);
    }
}
