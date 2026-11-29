<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class TelegramBotState extends Model
{
    protected $primaryKey = 'telegram_user_id';

    public $incrementing = false;

    protected $keyType = 'int';

    protected $guarded = [];

    protected function casts(): array
    {
        return [
            'telegram_user_id' => 'integer',
            'payload' => 'array',
            'expires_at' => 'datetime',
        ];
    }

    public function isExpired(): bool
    {
        return $this->expires_at->isPast();
    }
}
