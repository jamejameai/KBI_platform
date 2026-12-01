<?php

namespace App\Services\Telegram;

use App\Enums\OrderStatus;
use App\Models\Business;
use App\Models\Order;
use App\Models\TelegramAccount;
use App\Models\TelegramBotState;
use App\Models\TelegramMiniApp;
use App\Services\EntitlementService;
use App\Services\OrderService;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

/**
 * Handles updates on Bot 1 — KBI Official (business owners only):
 *  - Minimalist onboarding (Create Mini App / Sign In)
 *  - Clean shop management, preview, share link (pointing to Display Bot), own @BotFather setup
 *  - Live order receipt confirmation & completion buttons
 */
class MainBotHandler
{
    public function __construct(
        private TelegramApiClient $api,
        private TelegramMiniAppService $service,
        private EntitlementService $entitlements,
        private OrderService $orders,
        private OrderReceiptNotifier $receipts,
    ) {}

    /** @param array<string, mixed> $update */
    public function handle(array $update): void
    {
        $token = (string) config('services.telegram.bot_token');
        if ($token === '') {
            return;
        }

        if (isset($update['callback_query']) && is_array($update['callback_query'])) {
            $this->handleCallback($token, $update['callback_query']);

            return;
        }

        if (isset($update['message']) && is_array($update['message'])) {
            $this->handleMessage($token, $update['message']);
        }
    }

    /** @param array<string, mixed> $message */
    private function handleMessage(string $token, array $message): void
    {
        $chat = $message['chat'] ?? null;
        $from = $message['from'] ?? null;
        if (! is_array($chat) || ! is_array($from) || ($chat['type'] ?? '') !== 'private') {
            return;
        }

        $chatId = (int) $chat['id'];
        $tgUserId = (int) $from['id'];
        $messageId = isset($message['message_id']) ? (int) $message['message_id'] : null;
        $text = trim((string) ($message['text'] ?? ''));

        $account = TelegramAccount::query()->with('user')->where('telegram_user_id', $tgUserId)->first();
        $locale = $this->resolveLocale($account, $from);

        if (str_starts_with($text, '/start')) {
            TelegramBotState::query()->whereKey($tgUserId)->delete();
            $payload = trim(Str::after($text, '/start'));

            if (str_starts_with($payload, 'shop_')) {
                $this->sendCustomerRedirect($token, $chatId, trim(Str::after($payload, 'shop_')), $locale);

                return;
            }

            if (str_starts_with($payload, 'link_')) {
                $linked = $this->service->consumeLinkToken(trim(Str::after($payload, 'link_')), $this->normalizeTgUser($from), $chatId);
                if (! $linked) {
                    $msg = $locale === 'km'
                        ? "តំណភ្ជាប់នេះផុតកំណត់ហើយ។\nចុចខាងក្រោមដើម្បីចូលគណនី KBI របស់អ្នក។"
                        : "This link has expired.\nTap below to sign in to your KBI account.";
                    $this->api->sendMessage($token, $chatId, $msg, ['reply_markup' => $this->unlinkedKeyboard($locale)]);

                    return;
                }
                $this->sendOwnerDashboard($token, $chatId, $linked, $locale, null, $locale === 'km' ? '✓ បានភ្ជាប់គណនី KBI ហើយ' : '✓ KBI account connected');

                return;
            }

            if ($account && $account->user?->isActive()) {
                $this->refreshChatId($account, $chatId);
                $this->sendOwnerDashboard($token, $chatId, $account, $locale);
            } else {
                $this->sendUnlinkedWelcome($token, $chatId, $locale);
            }

            return;
        }

        if ($text === '/cancel' || $text === '/menu') {
            TelegramBotState::query()->whereKey($tgUserId)->delete();
            if ($account && $account->user?->isActive()) {
                $this->refreshChatId($account, $chatId);
                $this->sendOwnerDashboard($token, $chatId, $account, $locale);
            } else {
                $this->sendUnlinkedWelcome($token, $chatId, $locale);
            }

            return;
        }

        if ($text === '/help') {
            $help = $locale === 'km'
                ? "<b>KBI Official</b>\n\n/start — បើកផ្ទាំងម្ចាស់អាជីវកម្ម\n/menu — គ្រប់គ្រងហាង និងផលិតផល\n/cancel — បោះបង់"
                : "<b>KBI Official</b>\n\n/start — Owner home\n/menu — Manage shop & products\n/cancel — Cancel";
            $this->api->sendMessage($token, $chatId, $help);

            return;
        }

        $state = TelegramBotState::query()->find($tgUserId);
        if ($state && ! $state->isExpired()) {
            if ($state->state === 'awaiting_bot_token' && $account && $account->user?->isActive()) {
                $this->handleBotTokenInput($token, $chatId, $messageId, $text, $account, $state, $locale);

                return;
            }
        } elseif ($state) {
            $state->delete();
        }

        if ($account && $account->user?->isActive()) {
            $this->refreshChatId($account, $chatId);
            $this->sendOwnerDashboard($token, $chatId, $account, $locale);
        } else {
            $this->sendUnlinkedWelcome($token, $chatId, $locale);
        }
    }

    /** @param array<string, mixed> $callback */
    private function handleCallback(string $token, array $callback): void
    {
        $callbackId = (string) ($callback['id'] ?? '');
        $from = $callback['from'] ?? [];
        $message = $callback['message'] ?? [];
        $chatId = (int) ($message['chat']['id'] ?? 0);
        $messageId = isset($message['message_id']) ? (int) $message['message_id'] : null;
        $data = (string) ($callback['data'] ?? '');

        if ($chatId === 0 || ! is_array($from) || empty($from['id'])) {
            return;
        }

        $tgUserId = (int) $from['id'];
        $account = TelegramAccount::query()->with('user')->where('telegram_user_id', $tgUserId)->first();
        $locale = $this->resolveLocale($account, $from);

        if ($data === 'lang:km' || $data === 'lang:en') {
            $newLocale = $data === 'lang:km' ? 'km' : 'en';
            if ($account) {
                $account->forceFill(['language_code' => $newLocale])->save();
            }
            $this->api->answerCallbackQuery($token, $callbackId);
            if ($account && $account->user?->isActive()) {
                $this->sendOwnerDashboard($token, $chatId, $account, $newLocale, $messageId);
            } else {
                $this->sendUnlinkedWelcome($token, $chatId, $newLocale, $messageId);
            }

            return;
        }

        if ($data === 'flow:features') {
            $this->api->answerCallbackQuery($token, $callbackId);
            $this->sendFeaturesOverview($token, $chatId, $account, $locale, $messageId);

            return;
        }

        if ($data === 'flow:welcome' || $data === 'state:cancel') {
            TelegramBotState::query()->whereKey($tgUserId)->delete();
            $this->api->answerCallbackQuery($token, $callbackId);
            if ($account && $account->user?->isActive()) {
                $this->sendOwnerDashboard($token, $chatId, $account, $locale, $messageId);
            } else {
                $this->sendUnlinkedWelcome($token, $chatId, $locale, $messageId);
            }

            return;
        }

        if (! $account || ! $account->user?->isActive()) {
            $this->api->answerCallbackQuery($token, $callbackId, $locale === 'km' ? 'សូមចូលគណនី KBI ជាមុនសិន។' : 'Please sign in to KBI first.');
            $this->sendUnlinkedWelcome($token, $chatId, $locale, $messageId);

            return;
        }

        $this->refreshChatId($account, $chatId);

        if (str_starts_with($data, 'ord:')) {
            $this->handleOrderAction($token, $callbackId, $chatId, $messageId, $data, $account, $locale);

            return;
        }

        $business = $this->service->resolveActiveBusiness($account);

        if ($data === 'menu:home') {
            $this->api->answerCallbackQuery($token, $callbackId);
            $this->sendOwnerDashboard($token, $chatId, $account, $locale, $messageId);

            return;
        }

        if ($data === 'biz:list') {
            $this->api->answerCallbackQuery($token, $callbackId);
            $this->sendBusinessSwitcher($token, $chatId, $account, $locale, $messageId);

            return;
        }

        if (str_starts_with($data, 'biz:switch:')) {
            $targetId = (int) Str::after($data, 'biz:switch:');
            $target = $this->service->manageableBusinesses($account->user)->firstWhere('id', $targetId);
            if ($target) {
                $account->forceFill(['active_business_id' => $target->id])->save();
            }
            $this->api->answerCallbackQuery($token, $callbackId);
            $this->sendOwnerDashboard($token, $chatId, $account->fresh(['user']), $locale, $messageId);

            return;
        }

        if ($data === 'acct:unlink_confirm') {
            $this->api->answerCallbackQuery($token, $callbackId);
            $text = $locale === 'km'
                ? "ផ្តាច់គណនី Telegram នេះពី KBI?\nទិន្នន័យហាងរបស់អ្នកនៅរក្សាសុវត្ថិភាព។"
                : "Disconnect this Telegram account from KBI?\nYour shop and data stay safe.";
            $kb = ['inline_keyboard' => [[
                ['text' => $locale === 'km' ? 'បញ្ជាក់ការផ្តាច់' : 'Disconnect', 'callback_data' => 'acct:unlink'],
                ['text' => $locale === 'km' ? 'ត្រឡប់ក្រោយ' : 'Back', 'callback_data' => 'menu:home'],
            ]]];
            $this->sendOrEdit($token, $chatId, $messageId, $text, ['reply_markup' => $kb]);

            return;
        }

        if ($data === 'acct:unlink') {
            $this->service->unlinkTelegramUser($account);
            $this->api->answerCallbackQuery($token, $callbackId, $locale === 'km' ? 'បានផ្តាច់គណនី' : 'Disconnected');
            $this->sendUnlinkedWelcome($token, $chatId, $locale, $messageId);

            return;
        }

        if (! $business) {
            $this->api->answerCallbackQuery($token, $callbackId);
            $this->sendOwnerDashboard($token, $chatId, $account, $locale, $messageId);

            return;
        }

        if ($data === 'app:publish' || $data === 'app:unpublish') {
            $enable = $data === 'app:publish';
            try {
                $this->service->setPublished($business, $account->user, $enable);
                $this->api->answerCallbackQuery($token, $callbackId, $enable
                    ? ($locale === 'km' ? 'បានបើកហាង' : 'Shop is live')
                    : ($locale === 'km' ? 'បានផ្អាកហាង' : 'Shop paused'));
                $this->sendOwnerDashboard($token, $chatId, $account, $locale, $messageId);
            } catch (ValidationException $e) {
                $this->api->answerCallbackQuery($token, $callbackId, (string) collect($e->errors())->flatten()->first(), true);
            }

            return;
        }

        if ($data === 'app:share') {
            $this->api->answerCallbackQuery($token, $callbackId);
            $this->sendShareLinks($token, $chatId, $business, $locale);

            return;
        }

        if ($data === 'bot:setup') {
            $this->api->answerCallbackQuery($token, $callbackId);
            TelegramBotState::query()->updateOrCreate(
                ['telegram_user_id' => $tgUserId],
                [
                    'state' => 'awaiting_bot_token',
                    'payload' => ['business_id' => $business->id],
                    'expires_at' => now()->addMinutes(15),
                ]
            );
            $prompt = $locale === 'km'
                ? '<b>ភ្ជាប់ Bot ផ្ទាល់ខ្លួន</b> · '.e($business->name)."\n\n"
                    ."1. បើក @BotFather → <code>/newbot</code>\n"
                    ."2. ចម្លង API Token ហើយផ្ញើមកទីនេះ\n\n"
                    .'<i>សារ Token នឹងត្រូវលុបដោយស្វ័យប្រវត្តិ។</i>'
                : '<b>Connect Own Bot</b> · '.e($business->name)."\n\n"
                    ."1. Open @BotFather → <code>/newbot</code>\n"
                    ."2. Paste the API token here\n\n"
                    .'<i>Your token message is deleted automatically.</i>';

            $kb = ['inline_keyboard' => [
                [['text' => $locale === 'km' ? 'បោះបង់' : 'Cancel', 'callback_data' => 'state:cancel']],
            ]];
            $this->sendOrEdit($token, $chatId, $messageId, $prompt, ['reply_markup' => $kb]);

            return;
        }

        if ($data === 'bot:manage') {
            $this->api->answerCallbackQuery($token, $callbackId);
            $miniApp = $this->service->forBusiness($business);
            if (! $miniApp->hasCustomBot()) {
                $this->sendOwnerDashboard($token, $chatId, $account, $locale, $messageId);

                return;
            }
            $synced = $miniApp->webhook_registered_at
                ? ($locale === 'km' ? 'សកម្ម' : 'Active')
                : ($locale === 'km' ? 'ត្រូវការធ្វើបច្ចុប្បន្នភាព' : 'Needs sync');
            $text = '<b>@'.e((string) $miniApp->custom_bot_username)."</b> · {$synced}\n"
                .e((string) $miniApp->customBotLink());

            $kb = ['inline_keyboard' => [
                [
                    ['text' => $locale === 'km' ? 'ធ្វើបច្ចុប្បន្នភាព' : 'Re-sync', 'callback_data' => 'bot:sync'],
                    ['text' => $locale === 'km' ? 'ផ្តាច់ Bot' : 'Disconnect', 'callback_data' => 'bot:disconnect_confirm'],
                ],
                [['text' => $locale === 'km' ? 'ត្រឡប់ក្រោយ' : 'Back', 'callback_data' => 'menu:home']],
            ]];
            $this->sendOrEdit($token, $chatId, $messageId, $text, ['reply_markup' => $kb]);

            return;
        }

        if ($data === 'bot:sync') {
            $miniApp = $this->service->forBusiness($business);
            $res = $this->service->syncCustomBot($business, $miniApp);
            $this->api->answerCallbackQuery($token, $callbackId, $res['ok']
                ? ($locale === 'km' ? 'បានធ្វើបច្ចុប្បន្នភាព' : 'Synced')
                : ($res['warning'] ?? 'Sync failed'), ! $res['ok']);
            $this->sendOwnerDashboard($token, $chatId, $account, $locale, $messageId, $res['warning']);

            return;
        }

        if ($data === 'bot:disconnect_confirm') {
            $this->api->answerCallbackQuery($token, $callbackId);
            $text = $locale === 'km'
                ? 'ផ្តាច់ Bot ផ្ទាល់ខ្លួន? ហាងនឹងប្រើ Display Bot របស់ KBI វិញ។'
                : 'Disconnect your own bot? Your shop will use the KBI Display Bot link.';
            $kb = ['inline_keyboard' => [[
                ['text' => $locale === 'km' ? 'ផ្តាច់ Bot' : 'Disconnect', 'callback_data' => 'bot:disconnect'],
                ['text' => $locale === 'km' ? 'ត្រឡប់ក្រោយ' : 'Back', 'callback_data' => 'bot:manage'],
            ]]];
            $this->sendOrEdit($token, $chatId, $messageId, $text, ['reply_markup' => $kb]);

            return;
        }

        if ($data === 'bot:disconnect') {
            $this->service->disconnectCustomBot($business, $account->user);
            $this->api->answerCallbackQuery($token, $callbackId, $locale === 'km' ? 'បានផ្តាច់ Bot' : 'Bot disconnected');
            $this->sendOwnerDashboard($token, $chatId, $account, $locale, $messageId);

            return;
        }

        $this->api->answerCallbackQuery($token, $callbackId);
    }

    private function handleOrderAction(
        string $token,
        string $callbackId,
        int $chatId,
        ?int $messageId,
        string $data,
        TelegramAccount $account,
        string $locale,
    ): void {
        $parts = explode(':', $data);
        if (count($parts) !== 3) {
            $this->api->answerCallbackQuery($token, $callbackId);

            return;
        }
        [, $action, $orderIdStr] = $parts;
        $target = match ($action) {
            'accept' => OrderStatus::Accepted,
            'ready' => OrderStatus::Ready,
            'complete' => OrderStatus::Completed,
            'reject' => OrderStatus::Rejected,
            default => null,
        };
        if (! $target) {
            $this->api->answerCallbackQuery($token, $callbackId);

            return;
        }

        $order = Order::withoutGlobalScopes()
            ->with(['business.type', 'items' => fn ($q) => $q->withoutGlobalScopes()->with('modifiers')])
            ->find((int) $orderIdStr);

        if (! $order || ! $order->business) {
            $this->api->answerCallbackQuery($token, $callbackId, $locale === 'km' ? 'រកមិនឃើញការកុម្ម៉ង់' : 'Order not found', true);

            return;
        }

        if (! $account->user->canInBusiness('orders.manage', $order->business)) {
            $this->api->answerCallbackQuery($token, $callbackId, $locale === 'km' ? 'មិនមានសិទ្ធិ' : 'Not authorized', true);

            return;
        }

        try {
            $updated = $this->orders->transition($order, $target, $account->user);
        } catch (ValidationException $e) {
            $err = (string) collect($e->errors())->flatten()->first();
            $this->api->answerCallbackQuery($token, $callbackId, $err, true);

            return;
        }

        $updated->load(['business.type', 'items' => fn ($q) => $q->withoutGlobalScopes()->with('modifiers')]);
        $toast = match ($target) {
            OrderStatus::Accepted => $locale === 'km' ? '✓ បានបញ្ជាក់ការកុម្ម៉ង់' : '✓ Order confirmed',
            OrderStatus::Ready => $updated->fulfillment === 'delivery'
                ? ($locale === 'km' ? 'កំពុងដឹកជញ្ជូន' : 'Out for delivery')
                : ($locale === 'km' ? 'រួចរាល់' : 'Ready for pickup'),
            OrderStatus::Completed => $locale === 'km' ? '✓ បានបញ្ចប់' : '✓ Completed',
            OrderStatus::Rejected => $locale === 'km' ? 'បានបដិសេធ' : 'Order declined',
            default => 'Updated',
        };

        $this->api->answerCallbackQuery($token, $callbackId, $toast);

        $receiptText = $this->receipts->formatReceipt($updated, $locale);
        $keyboard = $this->receipts->receiptKeyboard($updated, $locale);
        $extra = $keyboard ? ['reply_markup' => $keyboard] : ['reply_markup' => ['inline_keyboard' => []]];
        $this->sendOrEdit($token, $chatId, $messageId, $receiptText, $extra);
    }

    private function handleBotTokenInput(
        string $token,
        int $chatId,
        ?int $messageId,
        string $text,
        TelegramAccount $account,
        TelegramBotState $state,
        string $locale,
    ): void {
        if ($messageId !== null) {
            $this->api->deleteMessage($token, $chatId, $messageId);
        }

        $businessId = (int) ($state->payload['business_id'] ?? 0);
        $business = $this->service->manageableBusinesses($account->user)->firstWhere('id', $businessId)
            ?? $this->service->resolveActiveBusiness($account);

        if (! $business) {
            $state->delete();
            $this->sendOwnerDashboard($token, $chatId, $account, $locale);

            return;
        }

        try {
            $result = $this->service->connectCustomBot($business, $account->user, $text);
            $state->delete();
            $miniApp = $result['mini_app'];
            $banner = ($locale === 'km' ? '✓ បានភ្ជាប់ @' : '✓ Connected @').e((string) $miniApp->custom_bot_username);
            if ($result['warning']) {
                $banner .= "\n".e($result['warning']);
            }
            $this->sendOwnerDashboard($token, $chatId, $account, $locale, null, $banner);
        } catch (ValidationException $e) {
            $err = (string) collect($e->errors())->flatten()->first();
            $msg = e($err)."\n\n".($locale === 'km' ? 'សូមផ្ញើ Token ម្តងទៀត ឬចុច /cancel' : 'Paste the token again or send /cancel.');
            $this->api->sendMessage($token, $chatId, $msg, [
                'reply_markup' => ['inline_keyboard' => [
                    [['text' => $locale === 'km' ? 'បោះបង់' : 'Cancel', 'callback_data' => 'state:cancel']],
                ]],
            ]);
        }
    }

    private function sendUnlinkedWelcome(string $token, int $chatId, string $locale, ?int $messageId = null): void
    {
        $text = $locale === 'km'
            ? "<b>KBI Official</b>\n\n"
                ."គ្រប់គ្រង Telegram Mini App ផលិតផល និងការកុម្ម៉ង់របស់ហាងអ្នកនៅកន្លែងតែមួយ។\n\n"
                .'ចាប់ផ្តើមដោយបង្កើតគណនី ឬចូលគណនី KBI របស់អ្នក៖'
            : "<b>KBI Official</b>\n\n"
                ."Manage your Telegram Mini App, products, and customer orders in one place.\n\n"
                .'Create a KBI account or sign in to start:';

        $this->sendOrEdit($token, $chatId, $messageId, $text, [
            'reply_markup' => $this->unlinkedKeyboard($locale),
        ]);
    }

    private function sendFeaturesOverview(
        string $token,
        int $chatId,
        ?TelegramAccount $account,
        string $locale,
        ?int $messageId = null,
    ): void {
        $text = $locale === 'km'
            ? "<b>របៀបដំណើរការ</b>\n\n"
                ."1. ចុះឈ្មោះ ឬចូលគណនី KBI\n"
                ."2. គ្រប់គ្រងផលិតផល និងតម្លៃ\n"
                ."3. ចែករំលែកតំណហាងឱ្យអតិថិជនទិញក្នុង Telegram\n"
                .'4. ទទួលវិក្កយបត្រ និងបញ្ជាក់ការកុម្ម៉ង់ភ្លាមៗនៅទីនេះ'
            : "<b>How it works</b>\n\n"
                ."1. Register or sign in with your KBI account\n"
                ."2. Manage your products and prices\n"
                ."3. Share your customer Mini App link\n"
                .'4. Receive order receipts and confirm orders right here';

        $rows = [];
        if ($account && $account->user?->isActive()) {
            $rows[] = [['text' => $locale === 'km' ? 'ត្រឡប់ក្រោយ' : 'Back', 'callback_data' => 'menu:home']];
        } else {
            $createBtn = $this->webAppOrUrlButton(
                $locale === 'km' ? 'បង្កើត Mini App' : 'Create Mini App',
                route('telegram.connect', ['mode' => 'register']),
            );
            if ($createBtn !== null) {
                $rows[] = [$createBtn];
            }
            $rows[] = [['text' => $locale === 'km' ? 'ត្រឡប់ក្រោយ' : 'Back', 'callback_data' => 'flow:welcome']];
        }

        $this->sendOrEdit($token, $chatId, $messageId, $text, [
            'reply_markup' => ['inline_keyboard' => $rows],
        ]);
    }

    /** @return array{inline_keyboard: list<list<array<string, mixed>>>} */
    private function unlinkedKeyboard(string $locale): array
    {
        $createBtn = $this->webAppOrUrlButton(
            $locale === 'km' ? 'បង្កើត Mini App' : 'Create Mini App',
            route('telegram.connect', ['mode' => 'register']),
        );
        $signInBtn = $this->webAppOrUrlButton(
            $locale === 'km' ? 'ចូលគណនី KBI' : 'Sign In',
            route('telegram.connect', ['mode' => 'login']),
        );

        $rows = [];
        if ($createBtn !== null) {
            $rows[] = [$createBtn];
        }
        if ($signInBtn !== null) {
            $rows[] = [$signInBtn];
        }
        $rows[] = [
            ['text' => $locale === 'km' ? 'របៀបដំណើរការ' : 'How it works', 'callback_data' => 'flow:features'],
            ['text' => $locale === 'km' ? 'English' : 'ខ្មែរ', 'callback_data' => $locale === 'km' ? 'lang:en' : 'lang:km'],
        ];

        return ['inline_keyboard' => $rows];
    }

    public function sendOwnerDashboard(
        string $token,
        int $chatId,
        TelegramAccount $account,
        string $locale,
        ?int $messageId = null,
        ?string $banner = null,
    ): void {
        $user = $account->user;
        $businesses = $this->service->manageableBusinesses($user);
        $business = $this->service->resolveActiveBusiness($account);

        $lines = [];
        if ($banner) {
            $lines[] = $banner;
            $lines[] = '';
        }

        if (! $business) {
            $lines[] = '<b>'.e($user->name).'</b>';
            $lines[] = $locale === 'km' ? 'មិនទាន់មានអាជីវកម្មទេ។ បង្កើតហាងដំបូងរបស់អ្នក៖' : 'No business yet. Create your first shop:';

            $rows = [];
            $newBizBtn = $this->webAppOrUrlButton(
                $locale === 'km' ? 'បង្កើតអាជីវកម្ម' : 'Create Business',
                route('telegram.connect', ['tab' => 'new-business']),
            );
            if ($newBizBtn !== null) {
                $rows[] = [$newBizBtn];
            }
            $rows[] = [['text' => $locale === 'km' ? 'ផ្តាច់គណនី' : 'Disconnect', 'callback_data' => 'acct:unlink_confirm']];

            $this->sendOrEdit($token, $chatId, $messageId, implode("\n", $lines), ['reply_markup' => ['inline_keyboard' => $rows]]);

            return;
        }

        $miniApp = $this->service->forBusiness($business);
        $productCount = $this->service->visibleProductCount($business, $miniApp);
        $title = ($locale === 'km' && $business->name_km) ? $business->name_km : $business->name;

        $status = $miniApp->is_enabled
            ? ($locale === 'km' ? '● កំពុងបើក' : '● Live')
            : ($locale === 'km' ? '○ បានផ្អាក' : '○ Paused');
        $prodLabel = TelegramMiniApp::isFoodOrCafe($business)
            ? ($locale === 'km' ? "{$productCount} មុខ (ម៉ឺនុយ + ផលិតផល)" : "{$productCount} items (Menu + Products)")
            : ($locale === 'km' ? "{$productCount} ផលិតផល" : "{$productCount} products");

        $lines[] = '<b>'.e($title).'</b>';
        $lines[] = "{$status} · {$prodLabel}";
        if ($miniApp->is_enabled) {
            $lines[] = '';
            $lines[] = '<code>'.e($miniApp->primaryShareUrl($business)).'</code>';
        }

        $rows = [];
        $manageBtn = $this->webAppOrUrlButton(
            $locale === 'km' ? 'គ្រប់គ្រងហាង និងផលិតផល' : 'Manage Shop & Products',
            route('telegram.connect'),
        );
        if ($manageBtn !== null) {
            $rows[] = [$manageBtn];
        }

        $secondRow = [];
        $previewBtn = $this->webAppOrUrlButton(
            $locale === 'km' ? 'សាកល្បងហាង' : 'Preview Shop',
            route('telegram.shop', $business->slug),
        );
        if ($previewBtn !== null) {
            $secondRow[] = $previewBtn;
        }
        if ($miniApp->is_enabled) {
            $secondRow[] = ['text' => $locale === 'km' ? 'តំណចែករំលែក' : 'Share Link', 'callback_data' => 'app:share'];
        }
        if ($secondRow) {
            $rows[] = $secondRow;
        }

        $rows[] = [
            $miniApp->is_enabled
                ? ['text' => $locale === 'km' ? 'ផ្អាកហាង' : 'Pause', 'callback_data' => 'app:unpublish']
                : ['text' => $locale === 'km' ? 'បើកហាង' : 'Publish', 'callback_data' => 'app:publish'],
            $miniApp->hasCustomBot()
                ? ['text' => '@'.$miniApp->custom_bot_username, 'callback_data' => 'bot:manage']
                : ['text' => $locale === 'km' ? 'Bot ផ្ទាល់ខ្លួន' : 'Own Bot', 'callback_data' => 'bot:setup'],
        ];

        $footerRow = [];
        if ($businesses->count() > 1) {
            $footerRow[] = ['text' => $locale === 'km' ? 'ប្តូរហាង' : 'Switch Shop', 'callback_data' => 'biz:list'];
        }
        $footerRow[] = ['text' => $locale === 'km' ? 'English' : 'ខ្មែរ', 'callback_data' => $locale === 'km' ? 'lang:en' : 'lang:km'];
        $footerRow[] = ['text' => $locale === 'km' ? 'ផ្តាច់' : 'Disconnect', 'callback_data' => 'acct:unlink_confirm'];
        $rows[] = $footerRow;

        $sentId = $this->sendOrEdit($token, $chatId, $messageId, implode("\n", $lines), [
            'reply_markup' => ['inline_keyboard' => $rows],
        ]);
        if ($sentId !== null && (int) $account->last_menu_message_id !== $sentId) {
            $account->forceFill(['last_menu_message_id' => $sentId])->save();
        }
    }

    /**
     * Silently refresh every linked owner's last dashboard message in place so
     * inline WebApp buttons immediately point to the current APP_URL after restart.
     */
    public function refreshAllDashboards(): int
    {
        $token = (string) config('services.telegram.bot_token');
        if ($token === '') {
            return 0;
        }

        $refreshed = 0;
        $accounts = TelegramAccount::query()
            ->with('user')
            ->whereNotNull('last_menu_message_id')
            ->get();

        foreach ($accounts as $account) {
            if (! $account->user || ! $account->user->isActive()) {
                continue;
            }
            $business = $this->service->resolveActiveBusiness($account);
            if (! $business) {
                continue;
            }
            $locale = $account->preferredLocale();
            $miniApp = $this->service->forBusiness($business);
            $productCount = $this->service->visibleProductCount($business, $miniApp);
            $title = ($locale === 'km' && $business->name_km) ? $business->name_km : $business->name;
            $status = $miniApp->is_enabled
                ? ($locale === 'km' ? '● កំពុងបើក' : '● Live')
                : ($locale === 'km' ? '○ បានផ្អាក' : '○ Paused');
            $prodLabel = TelegramMiniApp::isFoodOrCafe($business)
                ? ($locale === 'km' ? "{$productCount} មុខ (ម៉ឺនុយ + ផលិតផល)" : "{$productCount} items (Menu + Products)")
                : ($locale === 'km' ? "{$productCount} ផលិតផល" : "{$productCount} products");

            $lines = ['<b>'.e($title).'</b>', "{$status} · {$prodLabel}"];
            if ($miniApp->is_enabled) {
                $lines[] = '';
                $lines[] = '<code>'.e($miniApp->primaryShareUrl($business)).'</code>';
            }

            $businesses = $this->service->manageableBusinesses($account->user);
            $rows = [];
            if ($manageBtn = $this->webAppOrUrlButton($locale === 'km' ? 'គ្រប់គ្រងហាង និងផលិតផល' : 'Manage Shop & Products', route('telegram.connect'))) {
                $rows[] = [$manageBtn];
            }
            $secondRow = [];
            if ($previewBtn = $this->webAppOrUrlButton($locale === 'km' ? 'សាកល្បងហាង' : 'Preview Shop', route('telegram.shop', $business->slug))) {
                $secondRow[] = $previewBtn;
            }
            if ($miniApp->is_enabled) {
                $secondRow[] = ['text' => $locale === 'km' ? 'តំណចែករំលែក' : 'Share Link', 'callback_data' => 'app:share'];
            }
            if ($secondRow) {
                $rows[] = $secondRow;
            }
            $rows[] = [
                $miniApp->is_enabled
                    ? ['text' => $locale === 'km' ? 'ផ្អាកហាង' : 'Pause', 'callback_data' => 'app:unpublish']
                    : ['text' => $locale === 'km' ? 'បើកហាង' : 'Publish', 'callback_data' => 'app:publish'],
                $miniApp->hasCustomBot()
                    ? ['text' => '@'.$miniApp->custom_bot_username, 'callback_data' => 'bot:manage']
                    : ['text' => $locale === 'km' ? 'Bot ផ្ទាល់ខ្លួន' : 'Own Bot', 'callback_data' => 'bot:setup'],
            ];
            $footerRow = [];
            if ($businesses->count() > 1) {
                $footerRow[] = ['text' => $locale === 'km' ? 'ប្តូរហាង' : 'Switch Shop', 'callback_data' => 'biz:list'];
            }
            $footerRow[] = ['text' => $locale === 'km' ? 'English' : 'ខ្មែរ', 'callback_data' => $locale === 'km' ? 'lang:en' : 'lang:km'];
            $footerRow[] = ['text' => $locale === 'km' ? 'ផ្តាច់' : 'Disconnect', 'callback_data' => 'acct:unlink_confirm'];
            $rows[] = $footerRow;

            $res = $this->api->editMessageText(
                $token,
                (int) $account->chat_id,
                (int) $account->last_menu_message_id,
                implode("\n", $lines),
                ['reply_markup' => ['inline_keyboard' => $rows]],
            );
            if ($res['ok'] ?? false) {
                $refreshed++;
            }
        }

        return $refreshed;
    }

    private function sendBusinessSwitcher(string $token, int $chatId, TelegramAccount $account, string $locale, ?int $messageId = null): void
    {
        $businesses = $this->service->manageableBusinesses($account->user);
        $text = $locale === 'km' ? '<b>ជ្រើសរើសហាង</b>' : '<b>Select a shop</b>';
        $rows = [];
        foreach ($businesses as $b) {
            $prefix = (int) $account->active_business_id === (int) $b->id ? '✓ ' : '';
            $rows[] = [['text' => $prefix.$b->name, 'callback_data' => 'biz:switch:'.$b->id]];
        }
        $rows[] = [['text' => $locale === 'km' ? 'ត្រឡប់ក្រោយ' : 'Back', 'callback_data' => 'menu:home']];

        $this->sendOrEdit($token, $chatId, $messageId, $text, ['reply_markup' => ['inline_keyboard' => $rows]]);
    }

    private function sendShareLinks(string $token, int $chatId, Business $business, string $locale): void
    {
        $miniApp = $this->service->forBusiness($business);
        $title = ($locale === 'km' && $business->name_km) ? $business->name_km : $business->name;

        $lines = [
            '<b>'.e($title).'</b>',
            '',
            '<code>'.e($miniApp->primaryShareUrl($business)).'</code>',
            '',
            $locale === 'km'
                ? 'ផ្ញើតំណនេះទៅអតិថិជន ដើម្បីបើកហាងរបស់អ្នកផ្ទាល់ (មិនបាច់ចុច Start)។'
                : 'Send this link to customers to open your shop directly (no Start needed).',
        ];

        $rows = [];
        $openBtn = $this->webAppOrUrlButton($miniApp->buttonText($locale), route('telegram.shop', $business->slug));
        if ($openBtn !== null) {
            $rows[] = [$openBtn];
        }

        $this->api->sendMessage($token, $chatId, implode("\n", $lines), $rows ? ['reply_markup' => ['inline_keyboard' => $rows]] : []);
    }

    /** Clean fallback if someone opens an older `/start shop_<slug>` link on the owner bot. */
    private function sendCustomerRedirect(string $token, int $chatId, string $slug, string $locale): void
    {
        $business = Business::query()
            ->where('slug', $slug)
            ->where('status', 'active')
            ->with(['telegramMiniApp' => fn ($q) => $q->withoutGlobalScopes()])
            ->first();

        $miniApp = $business?->telegramMiniApp;
        if (! $business || ! $miniApp || ! $miniApp->is_enabled || ! $this->entitlements->allows($business, 'telegram_mini_app')) {
            $this->api->sendMessage($token, $chatId, $locale === 'km' ? 'ហាងនេះមិនទាន់បើកលក់ទេ។' : 'This shop is not open right now.');

            return;
        }

        $title = ($locale === 'km' && $business->name_km) ? $business->name_km : $business->name;
        $shopUrl = route('telegram.shop', $business->slug);
        $btn = $this->webAppOrUrlButton($miniApp->buttonText($locale), $shopUrl);
        $extra = $btn !== null ? ['reply_markup' => ['inline_keyboard' => [[$btn]]]] : [];

        $this->api->sendMessage($token, $chatId, '<b>'.e($title).'</b>', $extra);
    }

    /** @param array<string, mixed> $extra */
    private function sendOrEdit(string $token, int $chatId, ?int $messageId, string $text, array $extra = []): ?int
    {
        if ($messageId !== null) {
            $res = $this->api->editMessageText($token, $chatId, $messageId, $text, $extra);
            if ($res['ok'] ?? false) {
                return $messageId;
            }
        }
        $res = $this->api->sendMessage($token, $chatId, $text, $extra);

        return isset($res['result']['message_id']) ? (int) $res['result']['message_id'] : null;
    }

    /** @return array<string, mixed>|null */
    private function webAppOrUrlButton(string $label, string $url): ?array
    {
        if (str_starts_with($url, 'https://')) {
            return ['text' => $label, 'web_app' => ['url' => $url]];
        }
        if ($this->isValidTelegramUrl($url)) {
            return ['text' => $label, 'url' => $url];
        }

        return null;
    }

    private function isValidTelegramUrl(string $url): bool
    {
        $host = (string) parse_url($url, PHP_URL_HOST);

        return str_starts_with($url, 'https://') && $host !== '' && $host !== 'localhost' && ! str_starts_with($host, '127.');
    }

    /** @param array<string, mixed> $from */
    private function resolveLocale(?TelegramAccount $account, array $from): string
    {
        if ($account) {
            return $account->preferredLocale();
        }
        $code = strtolower((string) ($from['language_code'] ?? 'km'));

        return str_starts_with($code, 'en') ? 'en' : 'km';
    }

    private function refreshChatId(TelegramAccount $account, int $chatId): void
    {
        if ((int) $account->chat_id !== $chatId) {
            $account->forceFill(['chat_id' => $chatId])->save();
        }
    }

    /**
     * @param  array<string, mixed>  $from
     * @return array{id: int, first_name: ?string, last_name: ?string, username: ?string, language_code: ?string}
     */
    private function normalizeTgUser(array $from): array
    {
        return [
            'id' => (int) $from['id'],
            'first_name' => isset($from['first_name']) ? (string) $from['first_name'] : null,
            'last_name' => isset($from['last_name']) ? (string) $from['last_name'] : null,
            'username' => isset($from['username']) ? (string) $from['username'] : null,
            'language_code' => isset($from['language_code']) ? (string) $from['language_code'] : null,
        ];
    }
}
