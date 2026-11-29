<?php

namespace App\Http\Controllers\Telegram;

use App\Http\Controllers\Controller;
use App\Models\Business;
use App\Models\TelegramMiniApp;
use App\Services\Telegram\DisplayBotHandler;
use App\Services\Telegram\MainBotHandler;
use App\Services\Telegram\ShopBotHandler;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class WebhookController extends Controller
{
    public function main(Request $request, MainBotHandler $handler): JsonResponse
    {
        $token = (string) config('services.telegram.bot_token');
        $secret = (string) config('services.telegram.webhook_secret');
        if ($token === '' || $secret === '') {
            return response()->json(['ok' => false, 'error' => 'Telegram bot is not configured.'], 503);
        }

        $provided = (string) $request->header('X-Telegram-Bot-Api-Secret-Token', '');
        if ($provided === '' || ! hash_equals($secret, $provided)) {
            return response()->json(['ok' => false], 403);
        }

        $payload = $request->all();
        if (is_array($payload)) {
            $handler->handle($payload);
        }

        return response()->json(['ok' => true]);
    }

    public function display(Request $request, DisplayBotHandler $handler): JsonResponse
    {
        $token = (string) config('services.telegram_display.bot_token');
        $secret = (string) config('services.telegram_display.webhook_secret');
        if ($token === '' || $secret === '') {
            return response()->json(['ok' => false, 'error' => 'Telegram display bot is not configured.'], 503);
        }

        $provided = (string) $request->header('X-Telegram-Bot-Api-Secret-Token', '');
        if ($provided === '' || ! hash_equals($secret, $provided)) {
            return response()->json(['ok' => false], 403);
        }

        $payload = $request->all();
        if (is_array($payload)) {
            $handler->handle($payload);
        }

        return response()->json(['ok' => true]);
    }

    public function shop(Request $request, Business $business, ShopBotHandler $handler): JsonResponse
    {
        $miniApp = TelegramMiniApp::withoutGlobalScopes()
            ->where('business_id', $business->id)
            ->first();

        if (! $miniApp || ! $miniApp->hasCustomBot() || ! $miniApp->webhook_secret) {
            return response()->json(['ok' => false], 404);
        }

        $provided = (string) $request->header('X-Telegram-Bot-Api-Secret-Token', '');
        if ($provided === '' || ! hash_equals($miniApp->webhook_secret, $provided)) {
            return response()->json(['ok' => false], 403);
        }

        $payload = $request->all();
        if (is_array($payload)) {
            $handler->handle($business, $miniApp, $payload);
        }

        return response()->json(['ok' => true]);
    }
}
