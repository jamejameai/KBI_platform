<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class TelegramAccount extends Model
{
    protected $guarded = ['id'];

    protected function casts(): array
    {
        return [
            'telegram_user_id' => 'integer',
            'chat_id' => 'integer',
            'last_menu_message_id' => 'integer',
            'linked_at' => 'datetime',
        ];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function activeBusiness(): BelongsTo
    {
        return $this->belongsTo(Business::class, 'active_business_id');
    }

    public function displayHandle(): string
    {
        if ($this->username) {
            return '@'.$this->username;
        }

        return trim(($this->first_name ?? '').' '.($this->last_name ?? '')) ?: (string) $this->telegram_user_id;
    }

    public function preferredLocale(): string
    {
        $code = strtolower((string) ($this->language_code ?: $this->user?->locale ?: 'km'));

        return str_starts_with($code, 'en') ? 'en' : 'km';
    }
}
