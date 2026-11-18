<?php

namespace App\Support;

use InvalidArgumentException;

/**
 * Integer minor-unit money helpers. No floats are used in arithmetic.
 *
 * Exchange rates are expressed as "KHR per 1 USD" decimal strings
 * (e.g. "4105.5000") and converted to an integer scaled by 10^4.
 */
final class Money
{
    private const RATE_SCALE = 10000;

    public static function decimals(string $currency): int
    {
        $c = config("kbi.currencies.$currency");
        if (! $c) {
            throw new InvalidArgumentException("Unsupported currency [$currency]");
        }

        return $c['decimals'];
    }

    /** Parse user input like "1,234.5" into minor units without floats. */
    public static function parse(string|int|null $input, string $currency): int
    {
        $s = trim(str_replace([',', ' ', '$', '៛'], '', (string) $input));
        $s = self::khmerDigitsToLatin($s);
        if ($s === '' || ! preg_match('/^-?\d+(\.\d+)?$/', $s)) {
            throw new InvalidArgumentException('Invalid amount');
        }
        $neg = str_starts_with($s, '-');
        $s = ltrim($s, '-');
        $dec = self::decimals($currency);
        [$int, $frac] = array_pad(explode('.', $s, 2), 2, '');
        $roundUp = false;
        if (strlen($frac) > $dec) {
            $roundUp = (int) $frac[$dec] >= 5; // half-up on the first dropped digit
            $frac = substr($frac, 0, $dec);
        }
        $frac = str_pad($frac, $dec, '0');
        $minor = (int) ($int.$frac) + ($roundUp ? 1 : 0);

        return $neg ? -$minor : $minor;
    }

    /** Minor units → plain decimal string for form inputs ("12.50", "12000"). */
    public static function toDecimalString(int $minor, string $currency): string
    {
        $dec = self::decimals($currency);
        if ($dec === 0) {
            return (string) $minor;
        }
        $neg = $minor < 0;
        $abs = (string) abs($minor);
        $abs = str_pad($abs, $dec + 1, '0', STR_PAD_LEFT);
        $out = substr($abs, 0, -$dec).'.'.substr($abs, -$dec);

        return ($neg ? '-' : '').$out;
    }

    public static function format(int $minor, string $currency = 'USD'): string
    {
        $c = config("kbi.currencies.$currency");
        $dec = $c['decimals'];
        $neg = $minor < 0;
        $abs = abs($minor);
        $whole = intdiv($abs, 10 ** $dec);
        $frac = $dec ? '.'.str_pad((string) ($abs % (10 ** $dec)), $dec, '0', STR_PAD_LEFT) : '';
        $num = number_format($whole).$frac;
        $str = $c['symbol_after'] ? $num.$c['symbol'] : $c['symbol'].$num;

        return ($neg ? '-' : '').$str;
    }

    /**
     * Canonical decimal string for a stored rate: "4100.0000" → "4100", "4105.5000" → "4105.5",
     * "4100" → "4100". Only fractional zeros are trimmed (databases differ in how they return decimals).
     */
    public static function normalizeRate(string|int|float $rate): string
    {
        $s = trim((string) $rate);
        if (str_contains($s, '.')) {
            $s = rtrim(rtrim($s, '0'), '.');
        }

        return $s === '' ? '0' : $s;
    }

    public static function rateToScaled(string|int|float $rate): int
    {
        $s = (string) $rate;
        if (! preg_match('/^\d+(\.\d+)?$/', $s)) {
            throw new InvalidArgumentException('Invalid exchange rate');
        }
        [$int, $frac] = array_pad(explode('.', $s, 2), 2, '');
        $frac = substr(str_pad($frac, 4, '0'), 0, 4);
        $scaled = (int) ($int.$frac);
        if ($scaled <= 0) {
            throw new InvalidArgumentException('Exchange rate must be positive');
        }

        return $scaled;
    }

    /**
     * Convert minor units between USD and KHR using a KHR-per-USD rate.
     * Rounds half away from zero to the target currency's minor unit.
     */
    public static function convert(int $minor, string $from, string $to, string $khrPerUsd): int
    {
        if ($from === $to) {
            return $minor;
        }
        $rate = self::rateToScaled($khrPerUsd);
        if ($from === 'USD' && $to === 'KHR') {
            // riel = cents * rate / 100
            return self::divRound($minor * $rate, 100 * self::RATE_SCALE);
        }
        if ($from === 'KHR' && $to === 'USD') {
            // cents = riel * 100 / rate
            return self::divRound($minor * 100 * self::RATE_SCALE, $rate);
        }
        throw new InvalidArgumentException("Unsupported conversion $from→$to");
    }

    /** Integer division rounding half away from zero. */
    public static function divRound(int $num, int $den): int
    {
        $sign = (($num < 0) xor ($den < 0)) ? -1 : 1;
        $num = abs($num);
        $den = abs($den);

        return $sign * intdiv(2 * $num + $den, 2 * $den);
    }

    /** Percentage in basis points (1000 = 10%), rounded half-up. */
    public static function percentOf(int $minor, int $basisPoints): int
    {
        return self::divRound($minor * $basisPoints, 10000);
    }

    public static function khmerDigitsToLatin(string $s): string
    {
        return strtr($s, ['០' => '0', '១' => '1', '២' => '2', '៣' => '3', '៤' => '4',
            '៥' => '5', '៦' => '6', '៧' => '7', '៨' => '8', '៩' => '9']);
    }
}
