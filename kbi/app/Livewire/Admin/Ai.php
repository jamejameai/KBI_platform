<?php

namespace App\Livewire\Admin;

use App\Livewire\Admin\Concerns\AdminComponent;
use App\Models\AiUsageRecord;
use App\Models\PlatformSetting;
use App\Services\Ai\OpenAiCompatibleProvider;
use App\Services\AuditLogger;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Title;
use Livewire\Component;

/**
 * Provider credentials live in environment variables (never in the database
 * or the browser). This screen shows status, verifies the configured model
 * against the provider's live model list, and tunes demo behaviour.
 */
#[Layout('components.layouts.admin')]
#[Title('AI')]
class Ai extends Component
{
    use AdminComponent;

    public bool $demoEnabled = true;

    public string $demoDailyCap = '500';

    public string $systemNote = '';

    public ?array $verify = null;

    public function boot(): void
    {
        $this->requireSuper();
    }

    public function mount(): void
    {
        $this->demoEnabled = (bool) PlatformSetting::get('ai_demo_enabled', true);
        $this->demoDailyCap = (string) PlatformSetting::get('ai_demo_daily_cap', 500);
        $this->systemNote = (string) PlatformSetting::get('ai_system_note', '');
    }

    public function save(AuditLogger $audit): void
    {
        $this->validate(['demoDailyCap' => ['required', 'integer', 'min:0', 'max:100000'], 'systemNote' => ['nullable', 'string', 'max:500']]);
        PlatformSetting::put('ai_demo_enabled', $this->demoEnabled);
        PlatformSetting::put('ai_demo_daily_cap', (int) $this->demoDailyCap);
        PlatformSetting::put('ai_system_note', $this->systemNote);
        $audit->platform('ai.settings_updated', null, ['demo' => $this->demoEnabled, 'cap' => (int) $this->demoDailyCap]);
        $this->dispatch('toast', message: 'AI settings saved.');
    }

    public function verifyModel(): void
    {
        $this->verify = OpenAiCompatibleProvider::fromConfig(config('services.ai.provider', 'groq'))->verifyModel();
    }

    public function render()
    {
        $p = OpenAiCompatibleProvider::fromConfig(config('services.ai.provider', 'groq'));
        $key = (string) config('services.'.config('services.ai.provider', 'groq').'.key');

        return view('livewire.admin.ai', [
            'provider' => config('services.ai.provider'), 'configured' => $p->isConfigured(), 'model' => $p->model,
            'maskedKey' => $key ? substr($key, 0, 4).str_repeat('•', 8).substr($key, -4) : null,
            'fallback' => config('services.ai.fallback_provider'),
            'envDemo' => config('services.ai.demo_enabled'), 'envBusiness' => config('services.ai.business_enabled'),
            'stats' => AiUsageRecord::query()->where('created_at', '>=', now()->subDays(30))
                ->selectRaw('scope, status, COUNT(*) c, SUM(prompt_tokens) pt, SUM(completion_tokens) ct, AVG(latency_ms) lat')->groupBy('scope', 'status')->get(),
            'aiErrors' => AiUsageRecord::query()->where('status', 'error')->latest('id')->limit(15)->get(),
            'topBusinesses' => AiUsageRecord::query()->where('scope', 'business')->where('created_at', '>=', now()->startOfMonth())
                ->whereNotNull('business_id')->groupBy('business_id')->selectRaw('business_id, COUNT(*) c')->orderByDesc('c')->limit(10)->with([])->get(),
        ]);
    }
}
