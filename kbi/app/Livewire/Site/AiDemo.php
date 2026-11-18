<?php

namespace App\Livewire\Site;

use App\Models\AiUsageRecord;
use App\Models\PlatformSetting;
use App\Services\Ai\AssistantService;
use App\Services\Ai\DemoBusinessData;
use Illuminate\Support\Facades\RateLimiter;
use Livewire\Component;

/**
 * Public AI demonstration. It can only ever see DemoBusinessData — a fixed,
 * labelled sample dataset — never any merchant's records.
 */
class AiDemo extends Component
{
    public string $question = '';

    /** @var list<array{role:string, content:string, source?:string}> */
    public array $messages = [];

    public bool $compact = false;

    public function enabled(): bool
    {
        return (bool) config('services.ai.demo_enabled') && (bool) PlatformSetting::get('ai_demo_enabled', true);
    }

    public function ask(AssistantService $ai): void
    {
        $this->validate(['question' => ['required', 'string', 'max:300']]);
        if (! $this->enabled()) {
            $this->addError('question', __('The demo is paused right now. Please try again later.'));

            return;
        }
        $ip = request()->ip();
        $dailyCap = (int) PlatformSetting::get('ai_demo_daily_cap', 500);
        $usedToday = AiUsageRecord::query()->where('scope', 'demo')->where('created_at', '>=', now()->startOfDay())->count();
        if (RateLimiter::tooManyAttempts('ai-demo-min:'.$ip, 6) || RateLimiter::tooManyAttempts('ai-demo-day:'.$ip, 60) || $usedToday >= $dailyCap) {
            $ai->recordLimited('demo', null, null);
            $this->addError('question', __('The demo has reached its limit for now. Create a free account to use the assistant with your own data.'));

            return;
        }
        RateLimiter::hit('ai-demo-min:'.$ip, 60);
        RateLimiter::hit('ai-demo-day:'.$ip, 86400);

        $q = trim($this->question);
        $answer = $ai->ask(new DemoBusinessData, $q, array_slice($this->messages, -6), 'demo');
        $this->messages[] = ['role' => 'user', 'content' => $q];
        $this->messages[] = ['role' => 'assistant', 'content' => $answer['text'], 'source' => $answer['source']];
        $this->messages = array_slice($this->messages, -12);
        $this->question = '';
    }

    public function resetChat(): void
    {
        $this->messages = [];
        $this->resetErrorBag();
    }

    public function render()
    {
        return view('livewire.site.ai-demo', ['enabled' => $this->enabled()]);
    }
}
