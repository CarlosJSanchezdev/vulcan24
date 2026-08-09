<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class ServiceRequestResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'user_id' => $this->user_id,
            'vehicle_id' => $this->vehicle_id,
            'service_id' => $this->service_id,
            'technician_id' => $this->technician_id,
            'latitude' => $this->latitude,
            'longitude' => $this->longitude,
            'status' => $this->status,
            'notes' => $this->notes,
            'total_price' => $this->total_price,
            'scheduled_at' => $this->scheduled_at,
            'finished_at' => $this->finished_at,
            'created_at' => $this->created_at,
            'vehicle' => new VehicleResource($this->whenLoaded('vehicle')),
            'service' => new ServiceResource($this->whenLoaded('service')),
            'technician' => new TechnicianResource($this->whenLoaded('technician')),
            'user' => new UserResource($this->whenLoaded('user')),
            'evidences' => EvidenceResource::collection($this->whenLoaded('evidences')),
            'payment' => new PaymentResource($this->whenLoaded('payment')),
            'ratings' => RatingResource::collection($this->whenLoaded('ratings')),
        ];
    }
}
