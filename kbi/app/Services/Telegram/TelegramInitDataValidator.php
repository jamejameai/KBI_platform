<?php

namespace App\Services\Telegram;

/**
 * Cryptographic verification of Telegram Mini App `window.Telegram.WebApp.initData`.
 *
 * @see https://core.telegram.org/bots/webapps#validating-data-received-via-the-mini-app
 */
class TelegramInitDataValidator
{
    /**
     * Validate an `initData` query string against a bot token and return the
     * verified payload, or null when invalid or expired.
     *
     * @return array{
     *   user: array{id: int, first_name: string, last_name: ?string, username: ?string, language_code: ?string},
     *   auth_date: int,
     *   start_param: ?string,
     *   query_id: ?string
     * }|null
     */
    public function validate(string $initData, ?string $botToken = null): ?array
    {
        $token = $botToken ?? (string) config('services.telegram.bot_token');
        if ($initData === '' || $token === '') {
            return null;
        }

        $params = [];
        foreach (explode('&', $initData) as $pair) {
            if ($pair === '') {
                continue;
            }
            $parts = explode('=', $pair, 2);
            if (count($parts) !== 2) {
                return null;
            }
            $params[urldecode($parts[0])] = urldecode($parts[1]);
        }

        $hash = $params['hash'] ?? null;
        if (! is_string($hash) || ! preg_match('/^[0-9a-f]{64}$/i', $hash)) {
            return null;
        }
        unset($params['hash']);
        ksort($params);

        $lines = [];
        foreach ($params as $key => $value) {
            $lines[] = $key.'='.$value;
        }
        $dataCheckString = implode("\n", $lines);

        $secretKey = hash_hmac('sha256', $token, 'WebAppData', true);
        $expectedHash = hash_hmac('sha256', $dataCheckString, $secretKey);
        if (! hash_equals($expectedHash, strtolower($hash))) {
            return null;
        }

        $authDate = isset($params['auth_date']) ? (int) $params['auth_date'] : 0;
        $ttl = max(60, (int) config('services.telegram.init_data_ttl_seconds', 86400));
        $now = time();
        if ($authDate <= 0 || ($now - $authDate) > $ttl || ($authDate - $now) > 60) {
            return null;
        }

        if (! isset($params['user']) || ! is_string($params['user'])) {
            return null;
        }
        $user = json_decode($params['user'], true);
        if (! is_array($user) || empty($user['id']) || ! is_numeric($user['id'])) {
            return null;
        }

        return [
            'user' => [
                'id' => (int) $user['id'],
                'first_name' => (string) ($user['first_name'] ?? ''),
                'last_name' => isset($user['last_name']) && $user['last_name'] !== '' ? (string) $user['last_name'] : null,
                'username' => isset($user['username']) && $user['username'] !== '' ? (string) $user['username'] : null,
                'language_code' => isset($user['language_code']) && $user['language_code'] !== '' ? (string) $user['language_code'] : null,
            ],
            'auth_date' => $authDate,
            'start_param' => isset($params['start_param']) && $params['start_param'] !== '' ? (string) $params['start_param'] : null,
            'query_id' => isset($params['query_id']) && $params['query_id'] !== '' ? (string) $params['query_id'] : null,
        ];
    }
}
