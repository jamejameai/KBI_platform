<?php

namespace App\Enums;

enum OrderStatus: string
{
    case New = 'new';
    case Accepted = 'accepted';
    case Rejected = 'rejected';
    case Preparing = 'preparing';
    case Ready = 'ready';
    case Served = 'served';
    case Completed = 'completed';
    case Cancelled = 'cancelled';

    /** @return list<self> */
    public function allowedNext(): array
    {
        return match ($this) {
            self::New => [self::Accepted, self::Rejected, self::Cancelled],
            self::Accepted => [self::Preparing, self::Ready, self::Completed, self::Cancelled],
            self::Preparing => [self::Ready, self::Cancelled],
            self::Ready => [self::Served, self::Completed, self::Cancelled],
            self::Served => [self::Completed],
            self::Completed, self::Rejected, self::Cancelled => [],
        };
    }

    public function canTransitionTo(self $next): bool
    {
        return in_array($next, $this->allowedNext(), true);
    }

    public function isOpen(): bool
    {
        return ! in_array($this, [self::Completed, self::Rejected, self::Cancelled], true);
    }

    /** Statuses shown on the kitchen display. */
    public static function kitchen(): array
    {
        return [self::New, self::Accepted, self::Preparing, self::Ready];
    }

    public function label(): string
    {
        return __('order_status.'.$this->value);
    }
}
