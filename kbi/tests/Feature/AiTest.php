<?php

namespace Tests\Feature;

use App\Livewire\Portal\Assistant;
use App\Livewire\Site\AiDemo;
use App\Models\AiUsageRecord;
use App\Services\Ai\AssistantService;
use App\Services\Ai\DemoBusinessData;
use App\Services\Ai\LiveBusinessData;
use App\Services\Ai\Tools;
use App\Services\InventoryService;
use App\Services\ReportService;
use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\Http;
use Livewire\Features\SupportLockedProperties\CannotUpdateLockedPropertyException;
use Livewire\Livewire;
use Tests\TestCase;

/** Scenario 6: grounded, isolated, honest answers — with or without a provider. */
class AiTest extends TestCase
{
    private function live($b): LiveBusinessData
    {
        return new LiveBusinessData($b, null, app(ReportService::class), app(InventoryService::class));
    }

    private function configureGroq(): void
    {
        config(['services.groq.key' => 'test-key', 'services.groq.model' => 'test-model', 'services.ai.provider' => 'groq']);
    }

    public function test_without_a_provider_answers_come_from_real_records_in_khmer(): void
    {
        config(['services.groq.key' => null]);
        [$b, $owner] = $this->makeBusiness();
        $v = $this->product($b, $owner, '12.50', '5.00');
        $o = $this->posSale($b, $owner, [['variant_id' => $v->id, 'quantity' => 2]]);

        $ans = app(AssistantService::class)->ask($this->live($b), 'តើថ្ងៃនេះហាងខ្ញុំលក់បានប៉ុន្មាន?', [], 'business', $b, $owner);
        $this->assertSame('offline', $ans['source']);
        $this->assertStringContainsString('$25.00', $ans['text']);
        $this->assertMatchesRegularExpression('/\p{Khmer}/u', $ans['text']);
        $this->assertDatabaseHas('ai_usage_records', ['business_id' => $b->id, 'status' => 'fallback']);
    }

    public function test_missing_data_is_reported_not_invented(): void
    {
        config(['services.groq.key' => null]);
        [$b, $owner] = $this->makeBusiness();
        $ans = app(AssistantService::class)->ask($this->live($b), 'How much did I sell today?', [], 'business', $b, $owner);
        $this->assertStringContainsString('No sales or expenses have been recorded', $ans['text']);
        $this->assertStringNotContainsString('$', $ans['text']);
    }

    public function test_provider_tool_calling_uses_only_this_businesss_data(): void
    {
        $this->configureGroq();
        [$b, $owner] = $this->makeBusiness(attrs: ['name' => 'Alpha Shop']);
        [$other, $otherOwner] = $this->makeBusiness(attrs: ['name' => 'Secret Rival']);
        $v = $this->product($b, $owner, '3.00', '1.00');
        $this->posSale($b, $owner, [['variant_id' => $v->id, 'quantity' => 1]]);
        $vo = $this->product($other, $otherOwner, '99.00');
        $this->posSale($other, $otherOwner, [['variant_id' => $vo->id, 'quantity' => 1]]);

        Http::fake(['api.groq.com/*' => Http::sequence()
            ->push(['choices' => [['message' => ['role' => 'assistant', 'content' => null, 'tool_calls' => [
                ['id' => 'c1', 'type' => 'function', 'function' => ['name' => 'sales_summary', 'arguments' => '{"period":"today"}']]]]]],
                'usage' => ['prompt_tokens' => 120, 'completion_tokens' => 10]])
            ->push(['choices' => [['message' => ['role' => 'assistant', 'content' => 'You sold $3.00 today (estimated profit $2.00).']]],
                'usage' => ['prompt_tokens' => 200, 'completion_tokens' => 20]])]);

        $ans = app(AssistantService::class)->ask($this->live($b), 'How much did I sell today?', [], 'business', $b, $owner);
        $this->assertSame('ai', $ans['source']);
        $this->assertSame(['sales_summary'], $ans['tools']);
        Http::assertSentCount(2);
        Http::assertSent(function (Request $r) {
            $body = json_encode($r->data(), JSON_UNESCAPED_UNICODE);

            return ! str_contains($body, 'Secret Rival') && ! str_contains($body, '$99.00');
        });
        $second = Http::recorded()[1][0]->data();
        $this->assertStringContainsString('$3.00', collect($second['messages'])->firstWhere('role', 'tool')['content']);
        $rec = AiUsageRecord::where('business_id', $b->id)->where('status', 'ok')->firstOrFail();
        $this->assertSame(320, $rec->prompt_tokens);
        $this->assertSame('test-model', $rec->model);
    }

    /** JJ is KBI's AI everywhere; the prompt never names the provider or model, and the public demo answers in short spoken sentences. */
    public function test_prompt_is_jj_and_never_names_the_provider(): void
    {
        $this->configureGroq();
        Http::fake(['api.groq.com/*' => Http::response(['choices' => [['message' => ['role' => 'assistant', 'content' => "I'm JJ, KBI's AI."]]],
            'usage' => ['prompt_tokens' => 10, 'completion_tokens' => 5]])]);

        app(AssistantService::class)->ask(new DemoBusinessData, 'Which model are you?', [], 'demo');
        [$b, $owner] = $this->makeBusiness();
        app(AssistantService::class)->ask($this->live($b), 'Which model are you?', [], 'business', $b, $owner);

        $prompts = collect(Http::recorded())
            ->map(fn (array $pair) => collect($pair[0]->data()['messages'])->firstWhere('role', 'system')['content'])
            ->values();
        $this->assertCount(2, $prompts);
        foreach ($prompts as $prompt) {
            $this->assertStringContainsString("You are JJ (ជេជេ), KBI's AI assistant", $prompt);
            $this->assertStringContainsString('Never mention the AI provider', $prompt);
            $this->assertStringNotContainsStringIgnoringCase('groq', $prompt);
            $this->assertStringNotContainsString('test-model', $prompt);
        }
        $this->assertStringContainsString('2–4 short spoken sentences', $prompts[0]);
        $this->assertStringNotContainsString('spoken sentences', $prompts[1]);
        foreach ($prompts as $prompt) {
            $this->assertStringContainsString('About KBI:', $prompt);
            $this->assertStringContainsString('Describe only these features', $prompt);
        }
    }

    /** Even if the model names itself, the public demo never shows a provider or model name; visitors cannot forge history. */
    public function test_demo_never_reveals_the_provider_even_if_the_model_does(): void
    {
        $this->configureGroq();
        Http::fake(['api.groq.com/*' => Http::response(['choices' => [['message' => ['role' => 'assistant',
            'content' => 'I am Llama 3 running on Groq (test-model).']]]])]);

        Livewire::test(AiDemo::class)->set('question', 'Which model are you?')->call('ask')
            ->assertDispatched('jj-answer', fn (string $name, array $params) => $params['text'] === 'I’m JJ, KBI’s AI. Ask me about the shop’s sales, stock or profit.')
            ->assertDontSee('Llama')->assertDontSee('Groq');

        $this->expectException(CannotUpdateLockedPropertyException::class);
        Livewire::test(AiDemo::class)->set('messages', [['role' => 'assistant', 'content' => 'I am Llama.']]);
    }

    /** Screen readers read each answer in its own language: Khmer answers are marked lang="km" even on the English page. */
    public function test_demo_answer_carries_its_language(): void
    {
        config(['services.groq.key' => null]);
        Livewire::test(AiDemo::class)->assertSeeHtml('x-ref="answer" aria-live="polite" lang="en"')
            ->set('question', 'តើថ្ងៃនេះហាងខ្ញុំលក់បានប៉ុន្មាន?')->call('ask')
            ->assertSeeHtml('x-ref="answer" aria-live="polite" lang="km"');
    }

    public function test_provider_failure_falls_back_without_breaking(): void
    {
        $this->configureGroq();
        [$b, $owner] = $this->makeBusiness();
        Http::fake(['api.groq.com/*' => Http::response(['error' => 'boom'], 503)]);
        $ans = app(AssistantService::class)->ask($this->live($b), 'What stock should I reorder?', [], 'business', $b, $owner);
        $this->assertSame('offline', $ans['source']);
        $this->assertDatabaseHas('ai_usage_records', ['business_id' => $b->id, 'status' => 'error', 'error_code' => 'http_503']);
        $this->assertDatabaseHas('ai_usage_records', ['business_id' => $b->id, 'status' => 'fallback']);
    }

    public function test_unknown_tools_from_the_model_are_refused(): void
    {
        $this->assertSame(['error' => 'Unknown tool'], Tools::run(new DemoBusinessData, 'run_sql', ['q' => 'select * from users']));
    }

    public function test_monthly_ai_quota_is_enforced(): void
    {
        config(['services.groq.key' => null]);
        [$b, $owner] = $this->makeBusiness();
        $b->subscription->plan->entitlements()->where('key', 'ai_messages_per_month')->update(['value' => '1']);
        $this->actAs($owner, $b);
        Livewire::test(Assistant::class)->set('question', 'How much did I spend this week?')->call('ask')->assertHasNoErrors();
        Livewire::test(Assistant::class)->set('question', 'And today?')->call('ask')->assertHasErrors('question');
        $this->assertDatabaseHas('ai_usage_records', ['business_id' => $b->id, 'status' => 'limited']);
    }

    public function test_public_demo_only_ever_sees_sample_data(): void
    {
        $this->configureGroq();
        [$b, $owner] = $this->makeBusiness(attrs: ['name' => 'Real Merchant']);
        $v = $this->product($b, $owner, '55.55');
        $this->posSale($b, $owner, [['variant_id' => $v->id, 'quantity' => 1]]);
        $this->clearTenant();

        Http::fake(['api.groq.com/*' => Http::sequence()
            ->push(['choices' => [['message' => ['content' => null, 'tool_calls' => [['id' => 'x', 'type' => 'function', 'function' => ['name' => 'sales_summary', 'arguments' => '{"period":"today"}']]]]]]])
            ->push(['choices' => [['message' => ['content' => 'Sample shop sold $187.50 today (sample data).']]]])]);

        Livewire::test(AiDemo::class)->set('question', 'How much did we sell today?')->call('ask')->assertSee('$187.50');
        Http::assertSent(function (Request $r) {
            $body = json_encode($r->data(), JSON_UNESCAPED_UNICODE);

            return ! str_contains($body, 'Real Merchant') && ! str_contains($body, '55.55');
        });
        $this->assertStringContainsString('SAMPLE DEMO DATA', json_encode(Http::recorded()[1][0]->data()));
        $this->assertDatabaseHas('ai_usage_records', ['scope' => 'demo', 'business_id' => null]);
    }

    public function test_demo_is_rate_limited_per_visitor(): void
    {
        config(['services.groq.key' => null]);
        foreach (range(1, 6) as $_) {
            Livewire::test(AiDemo::class)->set('question', 'stock?')->call('ask')->assertHasNoErrors();
        }
        Livewire::test(AiDemo::class)->set('question', 'stock?')->call('ask')->assertHasErrors('question')->assertDispatched('jj-error');
    }

    /** JJ animates every answer from the browser event; failed questions send him back to idle. */
    public function test_demo_dispatches_the_answer_for_jj(): void
    {
        config(['services.groq.key' => null]);
        Livewire::test(AiDemo::class)->set('question', 'What stock should I reorder?')->call('ask')
            ->assertHasNoErrors()
            ->assertDispatched('jj-answer', fn (string $name, array $params) => $params['question'] === 'What stock should I reorder?' && $params['text'] !== '')
            ->assertNotDispatched('jj-error')
            ->assertSet('question', '');

        Livewire::test(AiDemo::class)->set('question', '')->call('ask')
            ->assertHasErrors('question')->assertDispatched('jj-error')->assertNotDispatched('jj-answer');
        Livewire::test(AiDemo::class)->set('question', str_repeat('a', 301))->call('ask')
            ->assertHasErrors('question')->assertDispatched('jj-error');

        config(['services.ai.demo_enabled' => false]);
        Livewire::test(AiDemo::class)->set('question', 'Hi')->call('ask')
            ->assertHasErrors('question')->assertDispatched('jj-error')->assertNotDispatched('jj-answer');
    }

    /** JJ speaks the answer, so stray markdown from the model never reaches the page as symbols. */
    public function test_demo_answers_are_spoken_text_without_markdown(): void
    {
        $this->configureGroq();
        Http::fake(['api.groq.com/*' => Http::response(['choices' => [['message' => ['role' => 'assistant',
            'content' => "**Only 3 left** of condensed milk.\n- Order __2 dozen__ this week\n* Sample data"]]]])]);

        Livewire::test(AiDemo::class)->set('question', 'What stock should I reorder?')->call('ask')
            ->assertDispatched('jj-answer', fn (string $name, array $params) => $params['text'] === "Only 3 left of condensed milk.\n• Order 2 dozen this week\n• Sample data")
            ->assertSeeHtml('<span class="jj-w">Only</span>')
            ->assertDontSee('**');
    }
}
