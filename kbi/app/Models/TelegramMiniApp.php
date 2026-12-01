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
     * True for restaurant, café, and beverage businesses where the Telegram Mini App
     * automatically combines Digital Menu items (`show_on_menu = true`) together with
     * regular catalog products (`show_on_menu = false`) in one unified storefront.
     */
    public static function isFoodOrCafe(Business $business): bool
    {
        $business->loadMissing('type');
        $key = strtolower((string) ($business->type?->key ?? ''));

        if (in_array($key, ['restaurant', 'beverage', 'cafe', 'coffee'], true)) {
            return true;
        }

        return $business->hasCapability('menu') && $business->hasCapability('kitchen');
    }

    /**
     * Whether this Mini App shows all active non-archived products (combining both
     * Digital Menu items and regular shop products). Always true for Restaurant & Café
     * businesses, or whenever the owner enables `show_all_products`.
     */
    public function includesAllProducts(?Business $business = null): bool
    {
        if ((bool) $this->show_all_products) {
            return true;
        }

        $b = $business ?? $this->business;

        return $b !== null && self::isFoodOrCafe($b);
    }

    /**
     * True when APP_URL is a temporary tunnel (e.g. *.trycloudflare.com) or local address
     * whose hostname changes on every restart.
     */
    public static function isEphemeralHost(?string $url = null): bool
    {
        $host = strtolower((string) parse_url($url ?? (string) config('app.url'), PHP_URL_HOST));
        if ($host === '' || $host === 'localhost' || str_starts_with($host, '127.')) {
            return true;
        }

        return str_ends_with($host, '.trycloudflare.com');
    }

    /**
     * Direct Telegram Mini App URL that opens the shop Mini App immediately inside
     * the KBI Display Bot on click (NOT an external website, NO Start or Open button tap).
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

    /** Universal Customer Display Bot deep link fallback (`/start shop_<slug>`). */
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

    /**
     * Primary Telegram link to share with customers:
     *  1. Owner's own white-label @BotFather bot, if connected.
     *  2. Direct Telegram Mini App link (`https://t.me/<display_bot>?startapp=shop_<slug>`)
     *     that launches straight into the Mini App inside Telegram (no website, no Start tap).
     *  3. Fallback: Display Bot `/start` deep link or web shop URL.
     */
    public function primaryShareUrl(?Business $business = null): string
    {
        $b = $business ?? $this->business;

        return $this->customBotLink()
            ?? $this->directMiniAppUrl($b)
            ?? $this->sharedBotLink($b)
            ?? route('telegram.shop', $b->slug);
    }
}
