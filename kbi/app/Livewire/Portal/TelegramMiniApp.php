<?php

namespace App\Livewire\Portal;

use App\Http\Controllers\TableQrController;
use App\Livewire\Concerns\InteractsWithBusiness;
use App\Services\EntitlementService;
use App\Services\Telegram\TelegramMiniAppService;
use Illuminate\Validation\ValidationException;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Title;
use Livewire\Component;

#[Layout('components.layouts.portal')]
#[Title('Telegram Mini App')]
class TelegramMiniApp extends Component
{
    use InteractsWithBusiness;

    protected string $permission = 'menu.manage';

    public array $form = [];

    public string $customBotToken = '';

    public ?string $connectLink = null;

    public ?string $connectLinkExpiresAt = null;

    public function mount(TelegramMiniAppService $service): void
    {
        $miniApp = $service->forBusiness($this->business());
        $this->fillForm($miniApp);
    }

    public function generateConnectLink(TelegramMiniAppService $service): void
    {
        $this->authorizeTo('menu.manage');
        $res = $service->createLinkToken(auth()->user(), $this->business());
        $this->connectLink = $res['deep_link'];
        $this->connectLinkExpiresAt = local_time($res['expires_at']);
        if (! $this->connectLink) {
            $this->toast(__('Set TELEGRAM_BOT_USERNAME in .env to enable 1-tap Telegram linking.'), 'error');

            return;
        }
        $this->toast(__('One-tap Telegram link ready. Open it in Telegram within 15 minutes.'));
    }

    public function disconnectTelegramAccount(TelegramMiniAppService $service): void
    {
        $this->authorizeTo('menu.manage');
        $account = auth()->user()->telegramAccount;
        if ($account) {
            $service->unlinkTelegramUser($account);
            $this->connectLink = null;
            $this->connectLinkExpiresAt = null;
            $this->toast(__('Telegram account disconnected.'));
        }
    }

    public function saveSettings(TelegramMiniAppService $service): void
    {
        $this->authorizeTo('menu.manage');
        $this->validate([
            'form.is_enabled' => ['boolean'],
            'form.show_all_products' => ['boolean'],
            'form.pickup_enabled' => ['boolean'],
            'form.delivery_enabled' => ['boolean'],
            'form.takeaway_enabled' => ['boolean'],
            'form.button_text_en' => ['nullable', 'string', 'max:64'],
            'form.button_text_km' => ['nullable', 'string', 'max:64'],
            'form.welcome_message_en' => ['nullable', 'string', 'max:600'],
            'form.welcome_message_km' => ['nullable', 'string', 'max:600'],
        ]);

        try {
            $miniApp = $service->updateSettings($this->business(), auth()->user(), $this->form);
            $this->fillForm($miniApp);
            $this->toast(__('Telegram Mini App settings saved.'));
        } catch (ValidationException $e) {
            $this->addError('form.is_enabled', (string) collect($e->errors())->flatten()->first());
        }
    }

    public function connectCustomBot(TelegramMiniAppService $service): void
    {
        $this->authorizeTo('menu.manage');
        $this->validate([
            'customBotToken' => ['required', 'string', 'max:120'],
        ], [], ['customBotToken' => __('bot token')]);

        try {
            $res = $service->connectCustomBot($this->business(), auth()->user(), $this->customBotToken);
            $this->customBotToken = '';
            $this->fillForm($res['mini_app']);
            $this->toast(
                $res['warning'] ?? __('Your own Telegram bot @:bot is now connected!', ['bot' => $res['mini_app']->custom_bot_username]),
                $res['warning'] ? 'error' : 'success'
            );
        } catch (ValidationException $e) {
            $this->addError('customBotToken', (string) collect($e->errors())->flatten()->first());
        }
    }

    public function syncCustomBot(TelegramMiniAppService $service): void
    {
        $this->authorizeTo('menu.manage');
        $miniApp = $service->forBusiness($this->business());
        $res = $service->syncCustomBot($this->business(), $miniApp);
        $this->toast(
            $res['warning'] ?? __('Bot webhook and Mini App menu button synced!'),
            $res['ok'] && ! $res['warning'] ? 'success' : 'error'
        );
    }

    public function disconnectCustomBot(TelegramMiniAppService $service): void
    {
        $this->authorizeTo('menu.manage');
        $miniApp = $service->disconnectCustomBot($this->business(), auth()->user());
        $this->fillForm($miniApp);
        $this->toast(__('Own bot disconnected. Your Mini App now uses the KBI Main Bot link.'));
    }

    private function fillForm(\App\Models\TelegramMiniApp $miniApp): void
    {
        $this->form = [
            'is_enabled' => $miniApp->is_enabled,
            'show_all_products' => $miniApp->show_all_products,
            'pickup_enabled' => $miniApp->pickup_enabled,
            'delivery_enabled' => $miniApp->delivery_enabled,
            'takeaway_enabled' => $miniApp->takeaway_enabled,
            'button_text_en' => $miniApp->button_text_en,
            'button_text_km' => $miniApp->button_text_km,
            'welcome_message_en' => (string) ($miniApp->welcome_message_en ?? ''),
            'welcome_message_km' => (string) ($miniApp->welcome_message_km ?? ''),
        ];
    }

    public function render(TelegramMiniAppService $service, EntitlementService $entitlements)
    {
        $b = $this->business();
        $miniApp = $service->forBusiness($b);
        $account = auth()->user()->telegramAccount()->first();
        $primaryUrl = $miniApp->primaryShareUrl($b);

        return view('livewire.portal.telegram-mini-app', [
            'b' => $b,
            'miniApp' => $miniApp,
            'account' => $account,
            'allowed' => $entitlements->allows($b, 'telegram_mini_app'),
            'botUsername' => (string) config('services.telegram.bot_username'),
            'botConfigured' => (string) config('services.telegram.bot_token') !== '' && (string) config('services.telegram.bot_username') !== '',
            'productCount' => $service->visibleProductCount($b, $miniApp),
            'primaryUrl' => $primaryUrl,
            'directMiniAppUrl' => $miniApp->directMiniAppUrl($b),
            'sharedBotUrl' => $miniApp->sharedBotLink($b),
            'customBotUrl' => $miniApp->customBotLink(),
            'shopWebUrl' => route('telegram.shop', $b->slug),
            'isEphemeralHost' => \App\Models\TelegramMiniApp::isEphemeralHost(),
            'qr' => TableQrController::svgFor($primaryUrl, 220),
            'connectQr' => $this->connectLink ? TableQrController::svgFor($this->connectLink, 180) : null,
        ]);
    }
}
