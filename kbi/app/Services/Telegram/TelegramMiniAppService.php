<?php

namespace App\Services\Telegram;

use App\Models\Business;
use App\Models\TelegramAccount;
use App\Models\TelegramBotState;
use App\Models\TelegramLinkToken;
use App\Models\TelegramMiniApp;
use App\Models\User;
use App\Services\AuditLogger;
use App\Services\EntitlementService;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

/**
 * Core orchestration for KBI Telegram account linking, per-business Mini Apps,
 * and optional white-label @BotFather bot connections.
 */
class TelegramMiniAppService
{
    public const BOT_TOKEN_PATTERN = '/^[0-9]{5,15}:[A-Za-z0-9_-]{20,80}$/';

    public function __construct(
        private TelegramApiClient $api,
        private EntitlementService $entitlements,
        private AuditLogger $audit,
    ) {}

    /**
     * Generate a short-lived one-time link token so an owner can connect their
     * KBI account in 1 tap from the KBI web portal.
     *
     * @return array{token: string, deep_link: ?string, expires_at: Carbon}
     */
    public function createLinkToken(User $user, ?Business $business = null): array
    {
        $rawToken = Str::random(32);
        $expiresAt = now()->addMinutes(15);

        DB::transaction(function () use ($user, $business, $rawToken, $expiresAt): void {
            TelegramLinkToken::query()
                ->where('user_id', $user->id)
                ->whereNull('used_at')
                ->delete();

            $record = new TelegramLinkToken([
                'user_id' => $user->id,
                'business_id' => $business?->id,
                'expires_at' => $expiresAt,
            ]);
            $record->token_hash = hash('sha256', $rawToken);
            $record->save();
        });

        $botUsername = (string) config('services.telegram.bot_username');

        return [
            'token' => $rawToken,
            'deep_link' => $botUsername !== '' ? "https://t.me/{$botUsername}?start=link_{$rawToken}" : null,
            'expires_at' => $expiresAt,
        ];
    }

    /**
     * Consume a one-time link token received via `/start link_<token>` in the KBI main bot.
     *
     * @param  array{id: int, first_name?: ?string, last_name?: ?string, username?: ?string, language_code?: ?string}  $tgUser
     */
    public function consumeLinkToken(string $rawToken, array $tgUser, int $chatId): ?TelegramAccount
    {
        if (! preg_match('/^[A-Za-z0-9]{20,64}$/', $rawToken)) {
            return null;
        }

        $hash = hash('sha256', $rawToken);
        $token = TelegramLinkToken::query()
            ->with(['user', 'business'])
            ->where('token_hash', $hash)
            ->first();

        if (! $token || ! $token->isUsable() || ! $token->user || ! $token->user->isActive()) {
            return null;
        }

        return DB::transaction(function () use ($token, $tgUser, $chatId): TelegramAccount {
            $token->forceFill(['used_at' => now()])->save();

            return $this->linkTelegramUser($token->user, $tgUser, $chatId, $token->business);
        });
    }

    /**
     * Link (or re-link) a verified Telegram user to a KBI user account.
     *
     * @param  array{id: int, first_name?: ?string, last_name?: ?string, username?: ?string, language_code?: ?string}  $tgUser
     */
    public function linkTelegramUser(User $user, array $tgUser, int $chatId, ?Business $preferredBusiness = null): TelegramAccount
    {
        return DB::transaction(function () use ($user, $tgUser, $chatId, $preferredBusiness): TelegramAccount {
            $tgId = (int) $tgUser['id'];

            // Remove any prior links owned by either this Telegram ID or this KBI user.
            TelegramAccount::query()
                ->where('telegram_user_id', $tgId)
                ->orWhere('user_id', $user->id)
                ->delete();

            $activeBusiness = $preferredBusiness && $this->canManageBusiness($user, $preferredBusiness)
                ? $preferredBusiness
                : $this->manageableBusinesses($user)->first();

            $account = TelegramAccount::query()->create([
                'user_id' => $user->id,
                'telegram_user_id' => $tgId,
                'chat_id' => $chatId,
                'username' => isset($tgUser['username']) && $tgUser['username'] !== '' ? Str::limit((string) $tgUser['username'], 64, '') : null,
                'first_name' => isset($tgUser['first_name']) && $tgUser['first_name'] !== '' ? Str::limit((string) $tgUser['first_name'], 120, '') : null,
                'last_name' => isset($tgUser['last_name']) && $tgUser['last_name'] !== '' ? Str::limit((string) $tgUser['last_name'], 120, '') : null,
                'language_code' => isset($tgUser['language_code']) && $tgUser['language_code'] !== '' ? Str::limit((string) $tgUser['language_code'], 12, '') : null,
                'active_business_id' => $activeBusiness?->id,
                'linked_at' => now(),
            ]);

            TelegramBotState::query()->whereKey($tgId)->delete();

            $this->audit->security('telegram.account_linked', [
                'telegram_user_id' => $tgId,
                'username' => $account->username,
            ], $user->id);

            return $account->fresh(['user', 'activeBusiness']);
        });
    }

    public function unlinkTelegramUser(TelegramAccount $account): void
    {
        $userId = $account->user_id;
        $tgId = $account->telegram_user_id;

        DB::transaction(function () use ($account, $tgId): void {
            TelegramBotState::query()->whereKey($tgId)->delete();
            $account->delete();
        });

        $this->audit->security('telegram.account_unlinked', [
            'telegram_user_id' => $tgId,
        ], $userId);
    }

    public function canManageBusiness(User $user, Business $business): bool
    {
        if (! $user->isActive() || ! $business->isActive()) {
            return false;
        }

        return $user->canInBusiness('settings.manage', $business)
            || $user->canInBusiness('menu.manage', $business);
    }

    /**
     * Businesses where the user is an active owner/manager allowed to configure the Telegram Mini App.
     *
     * @return Collection<int, Business>
     */
    public function manageableBusinesses(User $user): Collection
    {
        if (! $user->isActive()) {
            return new Collection;
        }

        $memberships = $user->activeMemberships()
            ->with(['business' => fn ($q) => $q->where('status', 'active')->with(['type', 'telegramMiniApp' => fn ($m) => $m->withoutGlobalScopes()])])
            ->get();

        $businesses = $memberships
            ->map->business
            ->filter(fn (?Business $b) => $b !== null && $this->canManageBusiness($user, $b))
            ->values();

        return new Collection($businesses->all());
    }

    public function resolveActiveBusiness(TelegramAccount $account): ?Business
    {
        $user = $account->user;
        if (! $user || ! $user->isActive()) {
            return null;
        }

        $manageable = $this->manageableBusinesses($user);
        if ($manageable->isEmpty()) {
            return null;
        }

        $selected = $manageable->firstWhere('id', $account->active_business_id)
            ?? $manageable->firstWhere('id', $user->current_business_id)
            ?? $manageable->first();

        if ($selected && (int) $account->active_business_id !== (int) $selected->id) {
            $account->forceFill(['active_business_id' => $selected->id])->save();
        }

        return $selected;
    }

    public function forBusiness(Business $business): TelegramMiniApp
    {
        $existing = TelegramMiniApp::withoutGlobalScopes()
            ->where('business_id', $business->id)
            ->first();

        if ($existing) {
            $existing->setRelation('business', $business);

            return $existing;
        }

        $business->loadMissing('type');

        $miniApp = new TelegramMiniApp([
            'is_enabled' => false,
            'mode' => 'shared',
            'show_all_products' => ! $business->hasCapability('menu') || TelegramMiniApp::isFoodOrCafe($business),
            'pickup_enabled' => (bool) $business->pickup_enabled,
            'delivery_enabled' => (bool) $business->delivery_enabled,
            'takeaway_enabled' => (bool) $business->takeaway_enabled,
            'button_text_en' => 'Open Shop',
            'button_text_km' => 'បើកហាង',
        ]);
        $miniApp->business_id = $business->id;
        $miniApp->save();
        $miniApp->setRelation('business', $business);

        return $miniApp;
    }

    public function setPublished(Business $business, User $actor, bool $enabled): TelegramMiniApp
    {
        $this->assertCanManage($actor, $business);
        if ($enabled && ! $this->entitlements->allows($business, 'telegram_mini_app')) {
            throw ValidationException::withMessages([
                'is_enabled' => __('Your current plan does not include Telegram Mini App.'),
            ]);
        }

        $miniApp = $this->forBusiness($business);
        $miniApp->is_enabled = $enabled;
        if ($enabled) {
            $miniApp->published_at ??= now();
            if (! $miniApp->pickup_enabled && ! $miniApp->delivery_enabled && ! $miniApp->takeaway_enabled) {
                $miniApp->pickup_enabled = true;
            }
        }
        $miniApp->save();

        if ($miniApp->hasCustomBot()) {
            $this->syncCustomBot($business, $miniApp);
        }

        $this->audit->business(
            $enabled ? 'telegram.mini_app_published' : 'telegram.mini_app_paused',
            $miniApp,
            ['mode' => $miniApp->mode],
            $business->id,
        );

        return $miniApp->fresh();
    }

    /**
     * @param  array{
     *   is_enabled?: bool,
     *   show_all_products?: bool,
     *   pickup_enabled?: bool,
     *   delivery_enabled?: bool,
     *   takeaway_enabled?: bool,
     *   button_text_en?: ?string,
     *   button_text_km?: ?string,
     *   welcome_message_en?: ?string,
     *   welcome_message_km?: ?string,
     * }  $data
     */
    public function updateSettings(Business $business, User $actor, array $data): TelegramMiniApp
    {
        $this->assertCanManage($actor, $business);
        $miniApp = $this->forBusiness($business);

        $isEnabled = array_key_exists('is_enabled', $data) ? (bool) $data['is_enabled'] : $miniApp->is_enabled;
        if ($isEnabled && ! $this->entitlements->allows($business, 'telegram_mini_app')) {
            throw ValidationException::withMessages([
                'is_enabled' => __('Your current plan does not include Telegram Mini App.'),
            ]);
        }

        $pickup = array_key_exists('pickup_enabled', $data) ? (bool) $data['pickup_enabled'] : $miniApp->pickup_enabled;
        $delivery = array_key_exists('delivery_enabled', $data) ? (bool) $data['delivery_enabled'] : $miniApp->delivery_enabled;
        $takeaway = array_key_exists('takeaway_enabled', $data) ? (bool) $data['takeaway_enabled'] : $miniApp->takeaway_enabled;

        if ($isEnabled && ! $pickup && ! $delivery && ! $takeaway) {
            throw ValidationException::withMessages([
                'pickup_enabled' => __('Enable at least one order method (Pickup, Delivery or Takeaway).'),
            ]);
        }

        $btnEn = trim((string) ($data['button_text_en'] ?? $miniApp->button_text_en));
        $btnKm = trim((string) ($data['button_text_km'] ?? $miniApp->button_text_km));

        $miniApp->fill([
            'is_enabled' => $isEnabled,
            'show_all_products' => array_key_exists('show_all_products', $data) ? (bool) $data['show_all_products'] : $miniApp->show_all_products,
            'pickup_enabled' => $pickup,
            'delivery_enabled' => $delivery,
            'takeaway_enabled' => $takeaway,
            'button_text_en' => Str::limit($btnEn !== '' ? $btnEn : 'Open Shop', 64, ''),
            'button_text_km' => Str::limit($btnKm !== '' ? $btnKm : 'បើកហាង', 64, ''),
            'welcome_message_en' => isset($data['welcome_message_en']) && trim((string) $data['welcome_message_en']) !== ''
                ? Str::limit(trim((string) $data['welcome_message_en']), 600, '')
                : null,
            'welcome_message_km' => isset($data['welcome_message_km']) && trim((string) $data['welcome_message_km']) !== ''
                ? Str::limit(trim((string) $data['welcome_message_km']), 600, '')
                : null,
        ]);

        if ($isEnabled && ! $miniApp->published_at) {
            $miniApp->published_at = now();
        }
        $miniApp->save();

        if ($miniApp->hasCustomBot()) {
            $this->syncCustomBot($business, $miniApp);
        }

        $this->audit->business('telegram.mini_app_updated', $miniApp, [
            'is_enabled' => $miniApp->is_enabled,
            'show_all_products' => $miniApp->show_all_products,
        ], $business->id);

        return $miniApp->fresh();
    }

    /**
     * Validate and connect a business owner's own @BotFather token, then configure
     * its webhook and Mini App chat menu button automatically.
     *
     * @return array{mini_app: TelegramMiniApp, webhook_synced: bool, warning: ?string}
     */
    public function connectCustomBot(Business $business, User $actor, string $rawToken): array
    {
        $this->assertCanManage($actor, $business);
        if (! $this->entitlements->allows($business, 'telegram_mini_app')) {
            throw ValidationException::withMessages([
                'custom_bot_token' => __('Your current plan does not include Telegram Mini App.'),
            ]);
        }

        $token = trim($rawToken);
        if (! preg_match(self::BOT_TOKEN_PATTERN, $token)) {
            throw ValidationException::withMessages([
                'custom_bot_token' => __('Invalid bot token format. Copy the full token from @BotFather.'),
            ]);
        }

        $mainToken = trim((string) config('services.telegram.bot_token'));
        $displayToken = trim((string) config('services.telegram_display.bot_token'));
        if (($mainToken !== '' && hash_equals($mainToken, $token)) || ($displayToken !== '' && hash_equals($displayToken, $token))) {
            throw ValidationException::withMessages([
                'custom_bot_token' => __('Please use your own bot token from @BotFather, not a KBI platform bot.'),
            ]);
        }

        $me = $this->api->getMe($token);
        if (! $me || empty($me['id']) || empty($me['username'])) {
            throw ValidationException::withMessages([
                'custom_bot_token' => __('Telegram rejected this token. Check that it was copied correctly from @BotFather.'),
            ]);
        }

        $botId = (int) $me['id'];
        $inUseByOther = TelegramMiniApp::withoutGlobalScopes()
            ->where('custom_bot_id', $botId)
            ->where('business_id', '!=', $business->id)
            ->exists();
        if ($inUseByOther) {
            throw ValidationException::withMessages([
                'custom_bot_token' => __('This Telegram bot is already connected to another KBI business.'),
            ]);
        }

        $miniApp = $this->forBusiness($business);
        $previousToken = $miniApp->custom_bot_token;
        if ($previousToken && $previousToken !== $token) {
            $this->api->deleteWebhook($previousToken);
        }

        $miniApp->custom_bot_token = $token;
        $miniApp->custom_bot_id = $botId;
        $miniApp->custom_bot_username = Str::limit((string) $me['username'], 64, '');
        $miniApp->custom_bot_name = Str::limit((string) ($me['first_name'] ?? $me['username']), 120, '');
        $miniApp->webhook_secret = Str::random(48);
        $miniApp->mode = 'custom_bot';
        $miniApp->is_enabled = true;
        $miniApp->published_at ??= now();
        if (! $miniApp->pickup_enabled && ! $miniApp->delivery_enabled && ! $miniApp->takeaway_enabled) {
            $miniApp->pickup_enabled = true;
        }
        $miniApp->save();

        $sync = $this->syncCustomBot($business, $miniApp);

        $this->audit->business('telegram.custom_bot_connected', $miniApp, [
            'bot_username' => $miniApp->custom_bot_username,
            'webhook_synced' => $sync['ok'],
        ], $business->id);

        return [
            'mini_app' => $miniApp->fresh(),
            'webhook_synced' => $sync['ok'],
            'warning' => $sync['warning'],
        ];
    }

    /**
     * Push webhook URL, Mini App menu button, and commands to a business's custom bot.
     *
     * @return array{ok: bool, warning: ?string}
     */
    public function syncCustomBot(Business $business, TelegramMiniApp $miniApp): array
    {
        if (! $miniApp->hasCustomBot()) {
            return ['ok' => false, 'warning' => __('No custom bot connected.')];
        }

        $shopUrl = route('telegram.shop', $business->slug);
        $webhookUrl = route('telegram.webhook.shop', $business->slug);

        if (! str_starts_with($shopUrl, 'https://') || ! str_starts_with($webhookUrl, 'https://')) {
            return [
                'ok' => false,
                'warning' => __('Bot verified and saved, but Telegram requires an HTTPS APP_URL to activate webhooks and the Mini App menu button.'),
            ];
        }

        $token = (string) $miniApp->custom_bot_token;
        $wh = $this->api->setWebhook($token, $webhookUrl, $miniApp->webhook_secret);
        $btn = $this->api->setChatMenuButton($token, $miniApp->buttonText($business->default_locale ?: 'km'), $shopUrl);
        $this->api->setMyCommands($token, [
            ['command' => 'start', 'description' => 'Open '.$business->name],
        ]);

        if (! ($wh['ok'] ?? false)) {
            return [
                'ok' => false,
                'warning' => __('Bot saved, but Telegram could not register the webhook: :msg', ['msg' => $wh['description'] ?? 'error']),
            ];
        }

        $miniApp->forceFill(['webhook_registered_at' => now()])->save();

        if (! ($btn['ok'] ?? false)) {
            return [
                'ok' => true,
                'warning' => __('Webhook is active, but the Menu Button could not be updated automatically.'),
            ];
        }

        return ['ok' => true, 'warning' => null];
    }

    public function disconnectCustomBot(Business $business, User $actor): TelegramMiniApp
    {
        $this->assertCanManage($actor, $business);
        $miniApp = $this->forBusiness($business);

        if ($miniApp->custom_bot_token) {
            $token = (string) $miniApp->custom_bot_token;
            $this->api->deleteWebhook($token);
            $this->api->resetChatMenuButton($token);
        }

        $oldUsername = $miniApp->custom_bot_username;
        $miniApp->custom_bot_token = null;
        $miniApp->custom_bot_id = null;
        $miniApp->custom_bot_username = null;
        $miniApp->custom_bot_name = null;
        $miniApp->webhook_secret = null;
        $miniApp->webhook_registered_at = null;
        $miniApp->mode = 'shared';
        $miniApp->save();

        $this->audit->business('telegram.custom_bot_disconnected', $miniApp, [
            'bot_username' => $oldUsername,
        ], $business->id);

        return $miniApp->fresh();
    }

    public function visibleProductCount(Business $business, TelegramMiniApp $miniApp): int
    {
        return $business->products()
            ->withoutGlobalScopes()
            ->where('business_id', $business->id)
            ->whereNull('archived_at')
            ->where('is_available', true)
            ->when(! $miniApp->includesAllProducts($business), fn ($q) => $q->where('show_on_menu', true))
            ->whereHas('variants', fn ($q) => $q->withoutGlobalScopes()->where('is_active', true))
            ->count();
    }

    private function assertCanManage(User $actor, Business $business): void
    {
        if (! $this->canManageBusiness($actor, $business)) {
            throw ValidationException::withMessages([
                'business' => __('You do not have permission to manage this business.'),
            ]);
        }
    }
}
