<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class Rate extends Model
{
    protected $fillable = [
        'service_id',
        'base_price',
        'per_km_price',
        'per_hour_price',
        'night_surcharge_pct',
        'weekend_surcharge_pct',
        'active',
        'effective_from',
    ];

    protected $casts = [
        'base_price' => 'decimal:2',
        'per_km_price' => 'decimal:2',
        'per_hour_price' => 'decimal:2',
        'night_surcharge_pct' => 'decimal:2',
        'weekend_surcharge_pct' => 'decimal:2',
        'active' => 'boolean',
        'effective_from' => 'date',
    ];

    public function service(): BelongsTo
    {
        return $this->belongsTo(Service::class);
    }
}
