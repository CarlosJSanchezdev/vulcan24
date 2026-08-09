<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class VehicleResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'brand' => $this->brand,
            'model' => $this->model,
            'year' => $this->year,
            'plate' => $this->plate,
            'fuel_type' => $this->fuel_type,
            'vehicle_type' => $this->vehicle_type,
            'created_at' => $this->created_at,
        ];
    }
}
