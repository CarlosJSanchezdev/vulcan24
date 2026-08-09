<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\StoreRatingRequest;
use App\Http\Resources\RatingResource;
use App\Models\Rating;
use App\Models\ServiceRequest;
use Illuminate\Http\JsonResponse;

class RatingController extends Controller
{
    public function store(StoreRatingRequest $request): JsonResponse
    {
        $serviceRequest = ServiceRequest::findOrFail($request->service_request_id);

        if ($serviceRequest->user_id !== auth()->id()) {
            return response()->json(['error' => 'Unauthorized'], 403);
        }

        if ($serviceRequest->status !== ServiceRequest::STATUS_FINISHED) {
            return response()->json(['error' => 'Service must be finished to rate'], 422);
        }

        if ($serviceRequest->ratings()->exists()) {
            return response()->json(['error' => 'Service already rated'], 422);
        }

        $rating = Rating::create(array_merge($request->validated(), [
            'service_request_id' => $serviceRequest->id,
            'rater_id' => auth()->id(),
        ]));

        if ($serviceRequest->technician) {
            $avgRating = $serviceRequest->technician->serviceRequests()
                ->whereHas('ratings')
                ->with('ratings')
                ->get()
                ->flatMap(fn($sr) => $sr->ratings)
                ->avg('score');

            $serviceRequest->technician->update(['rating' => round($avgRating, 2)]);
        }

        return response()->json([
            'message' => 'Rating submitted successfully',
            'rating' => new RatingResource($rating),
        ], 201);
    }
}
