<?php

namespace App\Services\Ai;

use Illuminate\Http\Client\ConnectionException;
use Illuminate\Http\Client\RequestException;
use Illuminate\Support\Facades\Http;

/**
 * Chat-completions client for OpenAI-compatible APIs (Groq by default).
 * The model id always comes from configuration — nothing is hardcoded.
 */
class OpenAiCompatibleProvider
{
    public function __construct(
        public readonly string $name,
        private readonly ?string $baseUrl,
        private readonly ?string $apiKey,
        public readonly ?string $model,
        private readonly int $timeout = 20,
    ) {}

    public static function fromConfig(string $name): self
    {
        $c = config("services.$name", []);

        return new self($name, $c['base_url'] ?? null, $c['key'] ?? null, $c['model'] ?? null, (int) config('services.ai.timeout', 20));
    }

    public function isConfigured(): bool
    {
        return (bool) ($this->baseUrl && $this->apiKey && $this->model);
    }

    /**
     * @return array{content: ?string, tool_calls: list<array{id:string,name:string,arguments:array}>, prompt_tokens:int, completion_tokens:int, raw_message: array}
     */
    public function chat(array $messages, array $tools = []): array
    {
        if (! $this->isConfigured()) {
            throw new AiUnavailable('not_configured');
        }
        $payload = ['model' => $this->model, 'messages' => $messages, 'temperature' => 0.2, 'max_tokens' => 700];
        if ($tools) {
            $payload['tools'] = $tools;
            $payload['tool_choice'] = 'auto';
        }
        try {
            $res = Http::baseUrl($this->baseUrl)->withToken($this->apiKey)->acceptJson()
                ->timeout($this->timeout)->connectTimeout(5)
                ->retry(2, 400, fn ($e) => $e instanceof ConnectionException
                    || ($e instanceof RequestException && $e->response->serverError()), throw: false)
                ->post('/chat/completions', $payload);
        } catch (ConnectionException) {
            throw new AiUnavailable('connection');
        }
        if ($res->status() === 429) {
            throw new AiUnavailable('rate_limited');
        }
        if (! $res->successful()) {
            throw new AiUnavailable('http_'.$res->status());
        }
        $msg = $res->json('choices.0.message') ?? [];
        $calls = [];
        foreach ($msg['tool_calls'] ?? [] as $c) {
            $args = json_decode($c['function']['arguments'] ?? '{}', true);
            $calls[] = ['id' => (string) ($c['id'] ?? ''), 'name' => (string) ($c['function']['name'] ?? ''), 'arguments' => is_array($args) ? $args : []];
        }

        return [
            'content' => $msg['content'] ?? null,
            'tool_calls' => $calls,
            'prompt_tokens' => (int) $res->json('usage.prompt_tokens', 0),
            'completion_tokens' => (int) $res->json('usage.completion_tokens', 0),
            'raw_message' => array_filter(['role' => 'assistant', 'content' => $msg['content'] ?? null, 'tool_calls' => $msg['tool_calls'] ?? null]),
        ];
    }

    /** Check the configured model is listed by the provider. */
    public function verifyModel(): array
    {
        if (! $this->isConfigured()) {
            return ['ok' => false, 'message' => 'Provider is not configured (base URL, API key and model are required).'];
        }
        try {
            $res = Http::baseUrl($this->baseUrl)->withToken($this->apiKey)->acceptJson()->timeout(10)->get('/models');
        } catch (ConnectionException) {
            return ['ok' => false, 'message' => 'Could not reach the provider.'];
        }
        if (! $res->successful()) {
            return ['ok' => false, 'message' => 'Provider returned HTTP '.$res->status().'.'];
        }
        $ids = collect($res->json('data', []))->pluck('id');

        return $ids->contains($this->model)
            ? ['ok' => true, 'message' => "Model “{$this->model}” is available."]
            : ['ok' => false, 'message' => "Model “{$this->model}” is not in the provider’s model list."];
    }
}
