<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class TelegramDisplaySession extends Model
{
    protected $primaryKey = 'chat_id';

    public $incrementing = false;

    protected $keyType = 'int';

    protected $guarded = [];

    protected function casts(): array
    {
        return [
            'chat_id' => 'integer',
            'message_id' => 'integer',
        ];
    }
}
