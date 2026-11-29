<?php

return [

    /*
    |--------------------------------------------------------------------------
    | Third Party Services
    |--------------------------------------------------------------------------
    |
    | This file is for storing the credentials for third party services such
    | as Resend, Postmark, AWS, and more. This file provides the de facto
    | location for this type of information, allowing packages to have
    | a conventional file to locate the various service credentials.
    |
    */

    'postmark' => [
        'key' => env('POSTMARK_API_KEY'),
    ],

    'resend' => [
        'key' => env('RESEND_API_KEY'),
    ],

    'ses' => [
        'key' => env('AWS_ACCESS_KEY_ID'),
        'secret' => env('AWS_SECRET_ACCESS_KEY'),
        'region' => env('AWS_DEFAULT_REGION', 'us-east-1'),
    ],

    'slack' => [
        'notifications' => [
            'bot_user_oauth_token' => env('SLACK_BOT_USER_OAUTH_TOKEN'),
            'channel' => env('SLACK_BOT_USER_DEFAULT_CHANNEL'),
        ],
    ],

    /*
    | AI providers (OpenAI-compatible chat completions). The model id is never
    | hardcoded: set GROQ_MODEL to a model currently listed by the provider and
    | verify it from Admin → AI.
    */
    'ai' => [
        'provider' => env('AI_PROVIDER', 'groq'),
        'fallback_provider' => env('AI_FALLBACK_PROVIDER'), // e.g. "ai_fallback"
        'demo_enabled' => (bool) env('AI_DEMO_ENABLED', true),
        'business_enabled' => (bool) env('AI_BUSINESS_ENABLED', true),
        'timeout' => (int) env('AI_TIMEOUT', 20),
    ],

    'groq' => [
        'base_url' => env('GROQ_BASE_URL', 'https://api.groq.com/openai/v1'),
        'key' => env('GROQ_API_KEY'),
        'model' => env('GROQ_MODEL'),
    ],

    'ai_fallback' => [
        'base_url' => env('AI_FALLBACK_BASE_URL'),
        'key' => env('AI_FALLBACK_API_KEY'),
        'model' => env('AI_FALLBACK_MODEL'),
    ],

    /*
    | Bot 1: KBI Official (business owners: onboarding, Mini App management,
    | products, testing, and live order receipts).
    */
    'telegram' => [
        'bot_token' => env('TELEGRAM_BOT_TOKEN'),
        'bot_username' => ltrim((string) env('TELEGRAM_BOT_USERNAME', ''), '@'),
        'mini_app_short_name' => trim((string) env('TELEGRAM_MINI_APP_SHORT_NAME', '')),
        'webhook_secret' => env('TELEGRAM_WEBHOOK_SECRET'),
        'admin_chat_id' => env('TELEGRAM_ADMIN_CHAT_ID'),
        'init_data_ttl_seconds' => (int) env('TELEGRAM_INIT_DATA_TTL', 86400),
    ],

    /*
    | Bot 2: Customer Mini App Display Bot (dedicated purely to hosting and
    | displaying business storefronts for buyers).
    */
    'telegram_display' => [
        'bot_token' => env('TELEGRAM_DISPLAY_BOT_TOKEN'),
        'bot_username' => ltrim((string) env('TELEGRAM_DISPLAY_BOT_USERNAME', ''), '@'),
        'mini_app_short_name' => trim((string) env('TELEGRAM_DISPLAY_MINI_APP_SHORT_NAME', '')),
        'direct_link' => (bool) env('TELEGRAM_DISPLAY_DIRECT_LINK', false),
        'webhook_secret' => env('TELEGRAM_DISPLAY_WEBHOOK_SECRET'),
    ],

];
