<?php

namespace App\Services;

use App\Models\ServiceRequest;
use App\Models\Technician;
use Illuminate\Support\Facades\DB;

class TechnicianAssignmentService
{
    public function assignNearestTechnician(ServiceRequest $serviceRequest): void
    {
        $technicians = Technician::where('availability', true)
            ->whereNotNull('latitude')
            ->whereNotNull('longitude')
            ->select('id', 'latitude', 'longitude')
            ->selectRaw(
                "(6371 * acos(cos(radians(?)) * cos(radians(latitude)) * cos(radians(longitude) - radians(?)) + sin(radians(?)) * sin(radians(latitude)))) AS distance",
                [$serviceRequest->latitude, $serviceRequest->longitude, $serviceRequest->latitude]
            )
            ->orderBy('distance')
            ->limit(1)
            ->first();

        if ($technicians) {
            DB::transaction(function () use ($serviceRequest, $technicians) {
                $serviceRequest->update([
                    'technician_id' => $technicians->id,
                    'status' => ServiceRequest::STATUS_ASSIGNED,
                ]);
                $technicians->update(['availability' => false]);
            });
        }
    }

    public function releaseTechnician(int $technicianId): void
    {
        Technician::where('id', $technicianId)->update(['availability' => true]);
    }
}
