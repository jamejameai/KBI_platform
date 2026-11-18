<?php

namespace App\Livewire\Portal;

use App\Livewire\Concerns\InteractsWithBusiness;
use App\Models\AiConversation;
use App\Services\Ai\AssistantService;
use App\Services\Ai\LiveBusinessData;
use App\Services\InventoryService;
use App\Services\ReportService;
use Illuminate\Support\Facades\RateLimiter;
use Livewire\Attributes\Layout;
use Livewire\Attributes\Locked;
use Livewire\Attributes\Title;
use Livewire\Component;

/**
 * Private business assistant. The model only sees aggregates returned by the
 * whitelisted tools, scoped to this business and the member's branches.
 */
#[Layout('components.layouts.portal')]
#[Title('Assistant')]
class Assistant extends Component
{
    use InteractsWithBusiness;

    protected string $permission = 'ai.use';

    public string $question = '';

    #[Locked]
    public ?int $conversationId = null;

    public function mount(): void
    {
        $this->conversationId = AiConversation::query()->where('business_id', $this->business()->id)->where('user_id', auth()->id())
            ->where('scope', 'business')->latest('id')->value('id');
    }

    private function conversation(): AiConversation
    {
        $c = $this->conversationId ? AiConversation::query()->where('business_id', $this->business()->id)->where('user_id', auth()->id())->find($this->conversationId) : null;
        if (! $c) {
            $c = AiConversation::create(['business_id' => $this->business()->id, 'user_id' => auth()->id(), 'scope' => 'business']);
            $this->conversationId = $c->id;
        }

        return $c;
    }

    public function ask(AssistantService $ai, ReportService $reports, InventoryService $inventory): void
    {
        $this->authorizeTo('ai.use');
        abort_unless(config('services.ai.business_enabled'), 503);
        $this->validate(['question' => ['required', 'string', 'max:1000']]);
        $b = $this->business();
        if (RateLimiter::tooManyAttempts('ai-business:'.auth()->id(), 20)) {
            $this->addError('question', __('Please wait a moment before asking again.'));

            return;
        }
        RateLimiter::hit('ai-business:'.auth()->id(), 60);
        $left = $ai->businessQuotaLeft($b);
        if ($left !== null && $left <= 0) {
            $ai->recordLimited('business', $b, auth()->user());
            $this->addError('question', __('You have used all AI questions included in your plan this month.'));

            return;
        }

        $c = $this->conversation();
        $history = $c->messages()->latest('id')->limit(8)->get()->reverse()->map(fn ($m) => ['role' => $m->role, 'content' => $m->content])->values()->all();
        $q = trim($this->question);
        $c->messages()->create(['role' => 'user', 'content' => $q]);
        $answer = $ai->ask(new LiveBusinessData($b, $this->branchIds(), $reports, $inventory), $q, $history, 'business', $b, auth()->user());
        $c->messages()->create(['role' => 'assistant', 'content' => $answer['text'], 'meta' => ['source' => $answer['source'], 'tools' => $answer['tools']]]);
        if (! $c->title) {
            $c->update(['title' => mb_substr($q, 0, 80)]);
        }
        $this->question = '';
    }

    public function newChat(): void
    {
        $this->conversationId = null;
    }

    public function render(AssistantService $ai)
    {
        $c = $this->conversationId ? AiConversation::query()->where('business_id', $this->business()->id)->where('user_id', auth()->id())->find($this->conversationId) : null;

        return view('livewire.portal.assistant', [
            'messages' => $c ? $c->messages()->get() : collect(),
            'quotaLeft' => $ai->businessQuotaLeft($this->business()),
            'providerReady' => count($ai->providers()) > 0,
            'enabled' => (bool) config('services.ai.business_enabled'),
        ]);
    }
}
