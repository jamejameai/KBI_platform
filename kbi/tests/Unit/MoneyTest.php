<?php

namespace Tests\Unit;

use App\Support\Money;
use InvalidArgumentException;
use Tests\TestCase;

class MoneyTest extends TestCase
{
    public function test_parses_usd_cents_and_whole_riel_without_floats(): void
    {
        $this->assertSame(150, Money::parse('1.5', 'USD'));
        $this->assertSame(123456, Money::parse('1,234.56', 'USD'));
        $this->assertSame(101, Money::parse('1.005', 'USD')); // half-up on the dropped digit
        $this->assertSame(12000, Money::parse('12,000', 'KHR'));
        $this->assertSame(12001, Money::parse('12000.5', 'KHR'));
        $this->assertSame(2500, Money::parse('២៥០០', 'KHR')); // Khmer digits
        $this->assertSame(-250, Money::parse('-2.50', 'USD'));
    }

    public function test_rejects_garbage(): void
    {
        $this->expectException(InvalidArgumentException::class);
        Money::parse('abc', 'USD');
    }

    public function test_formats_each_currency_with_its_own_decimals(): void
    {
        $this->assertSame('$1,234.50', Money::format(123450, 'USD'));
        $this->assertSame('12,000៛', Money::format(12000, 'KHR'));
        $this->assertSame('-$0.05', Money::format(-5, 'USD'));
        $this->assertSame('12.50', Money::toDecimalString(1250, 'USD'));
        $this->assertSame('0.05', Money::toDecimalString(5, 'USD'));
        $this->assertSame('12000', Money::toDecimalString(12000, 'KHR'));
    }

    public function test_converts_between_usd_and_khr_with_a_recorded_rate(): void
    {
        $this->assertSame(6150, Money::convert(150, 'USD', 'KHR', '4100'));
        $this->assertSame(150, Money::convert(6150, 'KHR', 'USD', '4100'));
        $this->assertSame(244, Money::convert(10000, 'KHR', 'USD', '4100')); // 2.439… → 2.44
        $this->assertSame(4106, Money::convert(100, 'USD', 'KHR', '4105.5')); // fractional rates
        $this->assertSame(999, Money::convert(999, 'USD', 'USD', '4100'));
    }

    public function test_never_assumes_4000_riel_per_dollar(): void
    {
        $this->assertNotSame(Money::convert(100, 'USD', 'KHR', '4000'), Money::convert(100, 'USD', 'KHR', '4100'));
    }

    /** Regression: SQLite returns decimals as "4100"; trimming zeros must not turn it into "41". */
    public function test_rate_normalisation_only_trims_fractional_zeros(): void
    {
        $this->assertSame('4100', Money::normalizeRate('4100'));
        $this->assertSame('4100', Money::normalizeRate('4100.0000'));
        $this->assertSame('4105.5', Money::normalizeRate('4105.5000'));
        $this->assertSame('4000', Money::normalizeRate(4000));
    }

    public function test_rounding_helpers(): void
    {
        $this->assertSame(3, Money::divRound(5, 2));
        $this->assertSame(-3, Money::divRound(-5, 2));
        $this->assertSame(100, Money::percentOf(1000, 1000)); // 10%
    }
}
