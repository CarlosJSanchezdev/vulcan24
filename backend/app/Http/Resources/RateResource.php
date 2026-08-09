<?php

namespace App\Http\Resources;

use Illuminate\Http\Resources\Json\JsonResource;

class RateResource extends JsonResource
{
    public function toArray($request): array
    {
        return [
            'id' => $this->id,
            'service_id' => $this->service_id,
            'service' => $this->whenLoaded('service', fn() => [
                'id' => $this->service->id,
                'name' => $this->service->name,
            ]),
            'base_price' => (float) $this->base_price,
            'per_km_price' => (float) $this->per_km_price,
            'per_hour_price' => (float) $this->per_hour_price,
            'night_surcharge_pct' => (float) $this->night_surcharge_pct,
            'weekend_surcharge_pct' => (float) $this->weekend_surcharge_pct,
            'active' => (bool) $this->active,
            'effective_from' => $this->effective_from?->toDateString(),
            'created_at' => $this->created_at,
            'updated_at' => $this->updated_at,
        ];
    }
}
