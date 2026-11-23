<?php

namespace App\Livewire\Site;

use App\Models\AiUsageRecord;
use App\Models\PlatformSetting;
use App\Services\Ai\AssistantService;
use App\Services\Ai\DemoBusinessData;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Validation\ValidationException;
use Illuminate\View\View;
use Livewire\Attributes\Locked;
use Livewire\Component;

/**
 * Public AI demonstration, presented by JJ · ជេជេ. It can only ever see DemoBusinessData — a fixed,
 * labelled sample dataset — never any merchant's records. Each answer is also sent to the browser
 * as a `jj-answer` event so JJ can speak it; every refusal sends `jj-error` so he returns to idle.
 */
class AiDemo extends Component
{
    /** Names a reply must never show on the public page (the configured provider and model are added at runtime). */
    private const PROVIDER_NAMES = '/\b(groq|llama|openai|chatgpt|gpt-?\d|mixtral|mistral|gemma|qwen|deepseek|anthropic|claude|gemini)\b/i';

    public string $question = '';

    /** @var list<array{role:string, content:string, source?:string}> Written only by the server, so visitors cannot forge history. */
    #[Locked]
    public array $messages = [];

    public function enabled(): bool
    {
        return (bool) config('services.ai.demo_enabled') && (bool) PlatformSetting::get('ai_demo_enabled', true);
    }

    public function ask(AssistantService $ai): void
    {
        try {
            $this->validate(['question' => ['required', 'string', 'max:300']]);
        } catch (ValidationException $e) {
            $this->dispatch('jj-error', message: (string) collect($e->errors())->flatten()->first());

            throw $e;
        }
        if (! $this->enabled()) {
            $this->refuse(__('The demo is paused right now. Please try again later.'));

            return;
        }
        $ip = request()->ip();
        $dailyCap = (int) PlatformSetting::get('ai_demo_daily_cap', 500);
        $usedToday = AiUsageRecord::query()->where('scope', 'demo')->where('created_at', '>=', now()->startOfDay())->count();
        if (RateLimiter::tooManyAttempts('ai-demo-min:'.$ip, 6) || RateLimiter::tooManyAttempts('ai-demo-day:'.$ip, 60) || $usedToday >= $dailyCap) {
            $ai->recordLimited('demo', null, null);
            $this->refuse(__('The demo has reached its limit for now. Create a free account to use the assistant with your own data.'));

            return;
        }
        RateLimiter::hit('ai-demo-min:'.$ip, 60);
        RateLimiter::hit('ai-demo-day:'.$ip, 86400);

        $q = trim($this->question);
        $answer = $ai->ask(new DemoBusinessData, $q, array_slice($this->messages, -6), 'demo');
        $text = $this->spoken($answer['text']);
        $this->messages[] = ['role' => 'user', 'content' => $q];
        $this->messages[] = ['role' => 'assistant', 'content' => $text, 'source' => $answer['source']];
        $this->messages = array_slice($this->messages, -12);
        $this->question = '';
        $this->dispatch('jj-answer', text: $text, question: $q);
    }

    /**
     * JJ says the answer out loud: drop markdown emphasis and turn list markers into bullets. A reply that
     * names an AI provider or model (despite the prompt) is replaced by JJ's own introduction.
     */
    private function spoken(string $text): string
    {
        $model = (string) config('services.'.config('services.ai.provider', 'groq').'.model');
        if (preg_match(self::PROVIDER_NAMES, $text) || ($model !== '' && stripos($text, $model) !== false)) {
            return __('I’m JJ, KBI’s AI. Ask me about the shop’s sales, stock or profit.');
        }
        $text = preg_replace('/\*\*(.+?)\*\*|__(.+?)__/su', '$1$2', $text);

        return trim(preg_replace('/^[ \t]*[-*][ \t]+/mu', '• ', $text));
    }

    /** The language most of the text is written in, so screen readers use the right voice. */
    private function language(string $text): string
    {
        return preg_match_all('/\p{Khmer}/u', $text) > preg_match_all('/[A-Za-z]/', $text) ? 'km' : 'en';
    }

    private function refuse(string $message): void
    {
        $this->addError('question', $message);
        $this->dispatch('jj-error', message: $message);
    }

    public function render(): View
    {
        $answers = collect($this->messages)->where('role', 'assistant')->pluck('content')->values();
        $answer = $answers->last() ?? __('សួស្តី! I’m JJ — ជេជេ, your KBI AI. Ask me about the shop’s sales, stock or profit.');

        return view('livewire.site.ai-demo', [
            'enabled' => $this->enabled(),
            'answerHtml' => $this->wordsHtml($answer),
            'answerIsKhmer' => preg_match('/\p{Khmer}/u', $answer) === 1,
            'answerLang' => $this->language($answer),
            'asked' => collect($this->messages)->where('role', 'user')->last()['content'] ?? null,
            'previous' => $answers->count() > 1 ? $answers[$answers->count() - 2] : null,
            'suggestions' => ['ថ្ងៃនេះហាងខ្ញុំលក់បានប៉ុន្មាន?', __('What stock should I reorder?'), __('Hi! What can KBI do?')],
            'statusLabels' => ['idle' => __('online'), 'listening' => __('listening…'), 'thinking' => __('thinking…'), 'speaking' => __('speaking')],
        ]);
    }

    /** The answer as escaped word spans (whitespace kept) so JJ can reveal it word by word; money stands out. */
    private function wordsHtml(string $text): string
    {
        return collect(preg_split('/(\s+)/u', $text, -1, PREG_SPLIT_DELIM_CAPTURE | PREG_SPLIT_NO_EMPTY))
            ->map(fn (string $part) => preg_match('/^\s+$/u', $part)
                ? e($part)
                : '<span class="jj-w'.(preg_match('/[$៛]/u', $part) ? ' is-money' : '').'">'.e($part).'</span>')
            ->implode('');
    }
}
