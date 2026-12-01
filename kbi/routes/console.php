<?php

use App\Models\TelegramMiniApp;
use App\Models\User;
use App\Services\AuditLogger;
use App\Services\SubscriptionService;
use App\Services\Telegram\DisplayBotHandler;
use App\Services\Telegram\MainBotHandler;
use App\Services\Telegram\TelegramApiClient;
use App\Services\Telegram\TelegramMiniAppService;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Schedule;
use Illuminate\Support\Facades\Validator;
use Illuminate\Support\Str;
use Illuminate\Validation\Rules\Password;

/*
| Secure first-administrator setup. There is no default admin account or
| password: run this once on the server; the password is prompted (hidden)
| or generated and shown a single time.
*/
Artisan::command('kbi:create-admin {email} {--name=KBI Admin} {--role=super_admin}', function (string $email) {
    $role = $this->option('role');
    if (! in_array($role, ['super_admin', 'support'], true)) {
        $this->error('Role must be super_admin or support.');

        return 1;
    }
    $typed = $this->input->isInteractive() ? (string) $this->secret('Password (leave empty to generate one)') : '';
    if ($typed !== '' && (string) $this->secret('Type the same password again') !== $typed) {
        // Hidden input makes typos invisible — refuse rather than save a password nobody knows.
        $this->error('The two passwords did not match. Nothing was changed; run the command again.');

        return 1;
    }
    $password = $typed !== '' ? $typed : Str::password(20);
    $v = Validator::make(['email' => $email, 'password' => $password], [
        'email' => ['required', 'email:rfc'], 'password' => ['required', Password::defaults()],
    ]);
    if ($v->fails()) {
        foreach ($v->errors()->all() as $e) {
            $this->error($e);
        }

        return 1;
    }
    $user = User::query()->firstOrNew(['email' => Str::lower($email)]);
    $user->name = $user->name ?: $this->option('name');
    $user->password = $password;
    $user->is_platform_admin = true;
    $user->platform_role = $role;
    $user->status = 'active';
    $user->email_verified_at ??= now();
    $user->save();
    app(AuditLogger::class)->platform('admin.created_via_cli', $user, ['role' => $role]);
    $this->info("Platform admin ready: {$user->email} ({$role})");
    if ($typed === '') {
        $this->line('Generated password: '.$password.'  ← shown once; store it in a password manager.');
    }

    return 0;
})->purpose('Create or promote a KBI platform administrator');

Artisan::command('kbi:expire-subscriptions', function (SubscriptionService $subs) {
    $this->info('Expired: '.$subs->expireLapsed());
})->purpose('Mark lapsed trials and paid periods as expired');

Schedule::command('kbi:expire-subscriptions')->hourly()->withoutOverlapping();
Schedule::command('queue:prune-failed --hours=168')->daily();

Artisan::command('kbi:telegram-setup {--delete-webhook : Remove webhooks instead of setting them (useful before local polling)} {--ping-admin : Send a ready message to TELEGRAM_ADMIN_CHAT_ID}', function (TelegramApiClient $api) {
    $token = (string) config('services.telegram.bot_token');
    if ($token === '') {
        $this->error('TELEGRAM_BOT_TOKEN is not set in .env.');

        return 1;
    }

    $me = $api->getMe($token);
    if (! $me) {
        $this->error('Telegram rejected TELEGRAM_BOT_TOKEN. Check your token from @BotFather.');

        return 1;
    }

    $username = (string) ($me['username'] ?? '');
    $this->info("Connected to KBI Main Bot: @{$username} (ID: {$me['id']})");

    $configuredUsername = (string) config('services.telegram.bot_username');
    if ($configuredUsername === '' || strtolower($configuredUsername) !== strtolower($username)) {
        $this->warn("Set TELEGRAM_BOT_USERNAME={$username} in your .env file.");
    }

    $api->setMyCommands($token, [
        ['command' => 'start', 'description' => 'Owner home'],
        ['command' => 'menu', 'description' => 'Manage shop & products'],
        ['command' => 'help', 'description' => 'Help'],
        ['command' => 'cancel', 'description' => 'Cancel'],
    ]);
    $this->info('Bot commands updated.');

    $displayToken = (string) config('services.telegram_display.bot_token');
    $displayUsername = '';
    $displayHasMainApp = false;
    if ($displayToken !== '') {
        $dMe = $api->getMe($displayToken);
        if (! $dMe) {
            $this->error('Telegram rejected TELEGRAM_DISPLAY_BOT_TOKEN.');

            return 1;
        }
        $displayUsername = (string) ($dMe['username'] ?? '');
        $displayHasMainApp = (bool) ($dMe['has_main_web_app'] ?? false);
        $this->info("Connected to Display Bot: @{$displayUsername} (ID: {$dMe['id']}, main_web_app=".($displayHasMainApp ? 'yes' : 'no').')');
        $api->setMyCommands($displayToken, [
            ['command' => 'start', 'description' => 'Browse shops'],
        ]);
    }

    if ($this->option('delete-webhook')) {
        $res = $api->deleteWebhook($token);
        if ($displayToken !== '') {
            $api->deleteWebhook($displayToken);
        }
        $this->info(($res['ok'] ?? false) ? 'Webhooks removed.' : 'Failed to remove webhook: '.($res['description'] ?? 'unknown'));

        return ($res['ok'] ?? false) ? 0 : 1;
    }

    $webhookUrl = route('telegram.webhook.main');
    $secret = (string) config('services.telegram.webhook_secret');
    if (! str_starts_with($webhookUrl, 'https://')) {
        $this->warn("APP_URL is not HTTPS ({$webhookUrl}). Telegram webhooks require HTTPS.");

        return 0;
    }
    if ($secret === '') {
        $this->error('TELEGRAM_WEBHOOK_SECRET is empty.');

        return 1;
    }

    $wh = $api->setWebhook($token, $webhookUrl, $secret);
    if (! ($wh['ok'] ?? false)) {
        $this->error('Failed to set owner bot webhook: '.($wh['description'] ?? 'unknown error'));

        return 1;
    }
    $this->info("Webhook registered: {$webhookUrl}");

    $connectUrl = route('telegram.connect', ['mode' => 'register']);
    if (str_starts_with($connectUrl, 'https://')) {
        $api->setChatMenuButton($token, 'Manage Shop', $connectUrl);
        $this->info("Owner bot menu button linked to: {$connectUrl}");
    }

    if ($displayToken !== '') {
        $displayWebhook = route('telegram.webhook.display');
        $displaySecret = (string) config('services.telegram_display.webhook_secret');
        if ($displaySecret === '') {
            $this->error('TELEGRAM_DISPLAY_WEBHOOK_SECRET is empty.');

            return 1;
        }
        $dWh = $api->setWebhook($displayToken, $displayWebhook, $displaySecret, ['message']);
        if (! ($dWh['ok'] ?? false)) {
            $this->error('Failed to set display bot webhook: '.($dWh['description'] ?? 'unknown error'));

            return 1;
        }
        $this->info("Display bot webhook registered: {$displayWebhook}");

        $launchUrl = route('telegram.launch');
        if (str_starts_with($launchUrl, 'https://')) {
            $api->setChatMenuButton($displayToken, 'Open Shops', $launchUrl);
            $this->info("Display bot menu button linked to: {$launchUrl}");
        }
        if (! $displayHasMainApp) {
            $this->warn("ACTION NEEDED (once in @BotFather) for 1-tap direct Telegram Mini App links (https://t.me/{$displayUsername}?startapp=shop_<slug>):");
            $this->line("  /mybots → @{$displayUsername} → Bot Settings → Configure Mini App → Enable Mini App → URL: {$launchUrl}");
        } elseif (TelegramMiniApp::isEphemeralHost()) {
            $this->warn("Quick tunnel URL changed — update @{$displayUsername} Main Mini App URL in @BotFather to: {$launchUrl}");
        }
    }

    // Silently refresh existing Telegram chat buttons in place so no already-open
    // chat message points at a previous ephemeral Cloudflare tunnel URL.
    $refreshedOwners = app(MainBotHandler::class)->refreshAllDashboards();
    $refreshedDisplay = app(DisplayBotHandler::class)->refreshRecentSessions();
    if ($refreshedOwners > 0 || $refreshedDisplay > 0) {
        $this->info("Refreshed existing chat buttons in place (owners: {$refreshedOwners}, shoppers: {$refreshedDisplay}).");
    }

    // Re-sync any connected custom @BotFather shop bots so their webhooks & menu buttons match APP_URL.
    $miniAppService = app(TelegramMiniAppService::class);
    $customApps = TelegramMiniApp::withoutGlobalScopes()
        ->with('business')
        ->where('mode', 'custom_bot')
        ->whereNotNull('custom_bot_token')
        ->whereNotNull('custom_bot_username')
        ->get();

    foreach ($customApps as $app) {
        if (! $app->business || ! $app->business->isActive()) {
            continue;
        }
        $sync = $miniAppService->syncCustomBot($app->business, $app);
        if ($sync['ok']) {
            $this->info("Custom shop bot synced: @{$app->custom_bot_username} ({$app->business->slug})");
        } else {
            $this->warn("Custom shop bot @{$app->custom_bot_username}: ".($sync['warning'] ?? 'sync failed'));
        }
    }

    if ($this->option('ping-admin')) {
        $adminChatId = (string) config('services.telegram.admin_chat_id');
        if ($adminChatId !== '') {
            $lines = [
                '<b>KBI Telegram Bots Ready</b>',
                '',
                'Owner Bot: @'.e($username),
            ];
            if ($displayUsername !== '') {
                $lines[] = 'Customer Display Bot: @'.e($displayUsername);
            }
            $lines[] = '';
            $lines[] = 'Send /start to begin.';

            $ping = $api->sendMessage($token, $adminChatId, implode("\n", $lines));
            $this->info(($ping['ok'] ?? false) ? "Ready message sent to admin chat {$adminChatId}." : 'Admin ping failed: '.($ping['description'] ?? 'unknown'));
        }
    }

    return 0;
})->purpose('Verify KBI Official & Display Telegram bots and register their webhooks and commands');

Artisan::command('kbi:telegram-poll {--once : Process one batch of updates and exit}', function (TelegramApiClient $api, MainBotHandler $handler) {
    $token = (string) config('services.telegram.bot_token');
    if ($token === '') {
        $this->error('TELEGRAM_BOT_TOKEN is not set in .env.');

        return 1;
    }

    $api->deleteWebhook($token);
    $this->info('Polling KBI Main Telegram Bot updates (Ctrl+C to stop)...');
    $offset = 0;

    do {
        $updates = $api->getUpdates($token, $offset, $this->option('once') ? 1 : 25);
        foreach ($updates as $update) {
            $offset = max($offset, ((int) ($update['update_id'] ?? 0)) + 1);
            try {
                $handler->handle($update);
            } catch (Throwable $e) {
                $this->error('Update error: '.$e->getMessage());
            }
        }
    } while (! $this->option('once'));

    return 0;
})->purpose('Long-poll KBI Main Telegram Bot locally without needing an HTTPS webhook');
