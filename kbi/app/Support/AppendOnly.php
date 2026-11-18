<?php

namespace App\Support;

/**
 * Financial and stock history must never be edited or deleted in place.
 * Corrections are new, opposite records.
 */
trait AppendOnly
{
    public static function bootAppendOnly(): void
    {
        static::updating(fn () => throw new \LogicException(static::class.' is append-only.'));
        static::deleting(fn () => throw new \LogicException(static::class.' is append-only.'));
    }
}
