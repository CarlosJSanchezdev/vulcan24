<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\StoreRateRequest;
use App\Http\Resources\RateResource;
use App\Models\Rate;
use App\Services\RateCalculator;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class RateController extends Controller
{
    public function __construct(private RateCalculator $calculator) {}

    public function index(): JsonResponse
    {
        $rates = Rate::with('service')
            ->orderBy('service_id')
            ->orderBy('active', 'desc')
            ->get();
        return response()->json(['data' => RateResource::collection($rates)]);
    }

    public function show(Rate $rate): JsonResponse
    {
        $rate->load('service');
        return response()->json(['data' => new RateResource($rate)]);
    }

    public function store(StoreRateRequest $request): JsonResponse
    {
        $rate = Rate::create($request->validated());
        $rate->load('service');
        return response()->json([
            'message' => 'Tarifa creada exitosamente',
            'data' => new RateResource($rate),
        ], 201);
    }

    public function update(StoreRateRequest $request, Rate $rate): JsonResponse
    {
        $rate->update($request->validated());
        $rate->load('service');
        return response()->json([
            'message' => 'Tarifa actualizada exitosamente',
            'data' => new RateResource($rate),
        ]);
    }

    public function destroy(Rate $rate): JsonResponse
    {
        $rate->delete();
        return response()->json(['message' => 'Tarifa eliminada exitosamente']);
    }

    public function calculate(Request $request): JsonResponse
    {
        $request->validate([
            'rate_id' => 'required|integer|exists:rates,id',
            'distance_km' => 'required|numeric|min:0',
            'estimated_hours' => 'required|numeric|min:0',
            'is_night' => 'nullable|boolean',
            'is_weekend' => 'nullable|boolean',
        ]);

        $rate = Rate::findOrFail($request->rate_id);
        $total = $this->calculator->calculate(
            $rate,
            (float) $request->distance_km,
            (float) $request->estimated_hours,
            (bool) $request->is_night,
            (bool) $request->is_weekend,
        );

        return response()->json([
            'data' => [
                'rate_id' => $rate->id,
                'base_price' => (float) $rate->base_price,
                'per_km_price' => (float) $rate->per_km_price,
                'per_hour_price' => (float) $rate->per_hour_price,
                'night_surcharge_pct' => (float) $rate->night_surcharge_pct,
                'weekend_surcharge_pct' => (float) $rate->weekend_surcharge_pct,
                'total_price' => $total,
            ],
        ]);
    }
}
