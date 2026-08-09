<?php

namespace App\Services;

use App\Models\Rate;
use Carbon\Carbon;

class RateCalculator
{
    public function calculate(Rate $rate, float $distanceKm, float $estimatedHours, bool $isNight, bool $isWeekend): float
    {
        $base = (float) $rate->base_price;
        $distanceCost = (float) $rate->per_km_price * $distanceKm;
        $hourCost = (float) $rate->per_hour_price * $estimatedHours;
        $subtotal = $base + $distanceCost + $hourCost;

        $surcharges = 0.0;
        if ($isNight) {
            $surcharges += $subtotal * ((float) $rate->night_surcharge_pct / 100);
        }
        if ($isWeekend) {
            $surcharges += $subtotal * ((float) $rate->weekend_surcharge_pct / 100);
        }

        return round($subtotal + $surcharges, 2);
    }

    public function isNight(Carbon $dateTime): bool
    {
        $hour = (int) $dateTime->hour;
        return $hour >= 21 || $hour < 6;
    }

    public function isWeekend(Carbon $dateTime): bool
    {
        return in_array((int) $dateTime->dayOfWeek, [Carbon::SATURDAY, Carbon::SUNDAY], true);
    }
}
