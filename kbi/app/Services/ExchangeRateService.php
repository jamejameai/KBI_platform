<?php

namespace App\Services;

use App\Models\Business;
use App\Models\ExchangeRate;
use App\Models\User;
use App\Support\Money;
use Illuminate\Validation\ValidationException;

class ExchangeRateService
{
    public function __construct(private AuditLogger $audit) {}

    public function set(Business $business, string $khrPerUsd, User $by): ExchangeRate
    {
        $khrPerUsd = trim(str_replace(',', '', Money::khmerDigitsToLatin($khrPerUsd)));
        try {
            $scaled = Money::rateToScaled($khrPerUsd);
        } catch (\InvalidArgumentException) {
            throw ValidationException::withMessages(['rate' => __('Enter a valid exchange rate.')]);
        }
        if ($scaled < 1000 * 10000 || $scaled > 10000 * 10000) {
            throw ValidationException::withMessages(['rate' => __('The rate must be between 1,000 and 10,000 riel per dollar.')]);
        }
        $rate = new ExchangeRate(['khr_per_usd' => $khrPerUsd, 'effective_at' => now(), 'set_by' => $by->id]);
        $rate->business_id = $business->id;
        $rate->save();
        $this->audit->business('settings.exchange_rate', $rate, ['khr_per_usd' => $khrPerUsd], $business->id);

        return $rate;
    }
}
