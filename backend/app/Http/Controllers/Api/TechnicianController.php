<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\TechnicianResource;
use App\Models\Technician;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

class TechnicianController extends Controller
{
    public function index(): AnonymousResourceCollection
    {
        $technicians = Technician::where('availability', true)
            ->with('user')
            ->get();

        return TechnicianResource::collection($technicians);
    }

    public function nearby(Request $request): AnonymousResourceCollection
    {
        $request->validate([
            'latitude' => 'required|numeric',
            'longitude' => 'required|numeric',
            'radius' => 'nullable|numeric',
        ]);

        $latitude = $request->latitude;
        $longitude = $request->longitude;
        $radius = $request->radius ?? 50;

        $technicians = Technician::where('availability', true)
            ->whereNotNull(['latitude', 'longitude'])
            ->selectRaw(
                "(6371 * acos(cos(radians(?)) * cos(radians(latitude)) * cos(radians(longitude) - radians(?)) + sin(radians(?)) * sin(radians(latitude)))) AS distance",
                [$latitude, $longitude, $latitude]
            )
            ->having('distance', '<=', $radius)
            ->orderBy('distance')
            ->with('user')
            ->get();

        return TechnicianResource::collection($technicians);
    }

    public function show(Technician $technician): JsonResponse
    {
        return response()->json(new TechnicianResource($technician->load('user')));
    }

    public function updateLocation(Request $request, Technician $technician): JsonResponse
    {
        if ($technician->user_id !== auth()->id()) {
            return response()->json(['error' => 'Unauthorized'], 403);
        }

        $request->validate([
            'latitude' => 'required|numeric',
            'longitude' => 'required|numeric',
        ]);

        $technician->update([
            'latitude' => $request->latitude,
            'longitude' => $request->longitude,
        ]);

        return response()->json([
            'message' => 'Location updated successfully',
            'technician' => new TechnicianResource($technician),
        ]);
    }

    public function updateStatus(Request $request, Technician $technician): JsonResponse
    {
        if ($technician->user_id !== auth()->id()) {
            return response()->json(['error' => 'Unauthorized'], 403);
        }

        $request->validate([
            'availability' => 'required|boolean',
        ]);

        $technician->update(['availability' => $request->availability]);

        return response()->json([
            'message' => 'Status updated successfully',
            'technician' => new TechnicianResource($technician),
        ]);
    }
}
