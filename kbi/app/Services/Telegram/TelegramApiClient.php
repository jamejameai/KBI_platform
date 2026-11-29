<?php

namespace App\Services\Telegram;

use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

/**
 * Thin Telegram Bot API client. Never logs bot tokens.
 */
class TelegramApiClient
{
    private const BASE_URL = 'https://api.telegram.org/bot';

    /**
     * @param  array<string, mixed>  $params
     * @return array{ok: bool, result?: mixed, description?: string, error_code?: int}
     */
    public function call(string $token, string $method, array $params = [], int $timeout = 10): array
    {
        if (trim($token) === '') {
            return ['ok' => false, 'description' => 'Missing bot token'];
        }

        try {
            $res = Http::timeout($timeout)
                ->acceptJson()
                ->asJson()
                ->post(self::BASE_URL.$token.'/'.$method, $params);

            $data = $res->json();
            if (is_array($data) && array_key_exists('ok', $data)) {
                if (! $data['ok']) {
                    Log::warning('telegram.api_failed', [
                        'method' => $method,
                        'status' => $res->status(),
                        'description' => $data['description'] ?? null,
                    ]);
                }

                return $data;
            }

            Log::warning('telegram.api_invalid_response', [
                'method' => $method,
                'status' => $res->status(),
            ]);

            return ['ok' => false, 'description' => 'Unexpected Telegram API response'];
        } catch (\Throwable $e) {
            Log::warning('telegram.api_error', [
                'method' => $method,
                'error' => class_basename($e),
            ]);

            return ['ok' => false, 'description' => 'Could not reach Telegram API'];
        }
    }

    /** @return array<string, mixed>|null */
    public function getMe(string $token): ?array
    {
        $res = $this->call($token, 'getMe');

        return ($res['ok'] ?? false) && is_array($res['result'] ?? null) ? $res['result'] : null;
    }

    /**
     * @param  array<string, mixed>  $extra
     * @return array{ok: bool, result?: mixed, description?: string}
     */
    public function sendMessage(string $token, int|string $chatId, string $text, array $extra = []): array
    {
        return $this->call($token, 'sendMessage', array_merge([
            'chat_id' => $chatId,
            'text' => $text,
            'parse_mode' => 'HTML',
            'link_preview_options' => ['is_disabled' => true],
        ], $extra));
    }

    /**
     * @param  array<string, mixed>  $extra
     * @return array{ok: bool, result?: mixed, description?: string}
     */
    public function editMessageText(string $token, int|string $chatId, int $messageId, string $text, array $extra = []): array
    {
        return $this->call($token, 'editMessageText', array_merge([
            'chat_id' => $chatId,
            'message_id' => $messageId,
            'text' => $text,
            'parse_mode' => 'HTML',
            'link_preview_options' => ['is_disabled' => true],
        ], $extra));
    }

    /** @return array{ok: bool, result?: mixed, description?: string} */
    public function answerCallbackQuery(string $token, string $callbackQueryId, ?string $text = null, bool $alert = false): array
    {
        $params = ['callback_query_id' => $callbackQueryId];
        if ($text !== null && $text !== '') {
            $params['text'] = $text;
            $params['show_alert'] = $alert;
        }

        return $this->call($token, 'answerCallbackQuery', $params);
    }

    public function deleteMessage(string $token, int|string $chatId, int $messageId): bool
    {
        $res = $this->call($token, 'deleteMessage', [
            'chat_id' => $chatId,
            'message_id' => $messageId,
        ]);

        return (bool) ($res['ok'] ?? false);
    }

    /**
     * @param  list<string>  $allowedUpdates
     * @return array{ok: bool, result?: mixed, description?: string}
     */
    public function setWebhook(string $token, string $url, ?string $secretToken = null, array $allowedUpdates = ['message', 'callback_query']): array
    {
        $params = [
            'url' => $url,
            'allowed_updates' => $allowedUpdates,
        ];
        if ($secretToken !== null && $secretToken !== '') {
            $params['secret_token'] = $secretToken;
        }

        return $this->call($token, 'setWebhook', $params);
    }

    /** @return array{ok: bool, result?: mixed, description?: string} */
    public function deleteWebhook(string $token, bool $dropPending = false): array
    {
        return $this->call($token, 'deleteWebhook', [
            'drop_pending_updates' => $dropPending,
        ]);
    }

    /** @return array{ok: bool, result?: mixed, description?: string} */
    public function setChatMenuButton(string $token, string $text, string $webAppUrl, ?int $chatId = null): array
    {
        $params = [
            'menu_button' => [
                'type' => 'web_app',
                'text' => $text,
                'web_app' => ['url' => $webAppUrl],
            ],
        ];
        if ($chatId !== null) {
            $params['chat_id'] = $chatId;
        }

        return $this->call($token, 'setChatMenuButton', $params);
    }

    /** @return array{ok: bool, result?: mixed, description?: string} */
    public function resetChatMenuButton(string $token, ?int $chatId = null): array
    {
        $params = ['menu_button' => ['type' => 'default']];
        if ($chatId !== null) {
            $params['chat_id'] = $chatId;
        }

        return $this->call($token, 'setChatMenuButton', $params);
    }

    /**
     * @param  list<array{command: string, description: string}>  $commands
     * @return array{ok: bool, result?: mixed, description?: string}
     */
    public function setMyCommands(string $token, array $commands): array
    {
        return $this->call($token, 'setMyCommands', ['commands' => $commands]);
    }

    /**
     * @return list<array<string, mixed>>
     */
    public function getUpdates(string $token, int $offset = 0, int $timeout = 25): array
    {
        $res = $this->call($token, 'getUpdates', [
            'offset' => $offset,
            'timeout' => $timeout,
            'allowed_updates' => ['message', 'callback_query'],
        ], $timeout + 10);

        return ($res['ok'] ?? false) && is_array($res['result'] ?? null) ? $res['result'] : [];
    }
}
