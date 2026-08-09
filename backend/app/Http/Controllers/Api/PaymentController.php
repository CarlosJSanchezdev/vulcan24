<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\StorePaymentRequest;
use App\Http\Resources\PaymentResource;
use App\Models\Payment;
use App\Models\ServiceRequest;
use App\Services\WompiService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class PaymentController extends Controller
{
    public function store(StorePaymentRequest $request): JsonResponse
    {
        $serviceRequest = ServiceRequest::with('user')->findOrFail($request->service_request_id);

        if ($serviceRequest->user_id !== auth()->id()) {
            return response()->json(['error' => 'Unauthorized'], 403);
        }

        if ($serviceRequest->payment) {
            return response()->json(['error' => 'Payment already exists'], 422);
        }

        if ($serviceRequest->status !== 'finished') {
            return response()->json(['error' => 'Service must be completed before payment'], 422);
        }

        $wompiService = new WompiService();
        $wompiResult = $wompiService->createPayment($serviceRequest, $request->method);

        if (!$wompiResult['success']) {
            return response()->json(['error' => $wompiResult['error']], 422);
        }

        $payment = Payment::create([
            'service_request_id' => $serviceRequest->id,
            'method' => $request->method,
            'amount' => $serviceRequest->total_price ?? $serviceRequest->service->base_price,
            'status' => Payment::STATUS_PENDING,
            'transaction_id' => $wompiResult['reference'],
            'payment_link' => $wompiResult['payment_link'],
            'payment_gateway' => 'wompi',
        ]);

        return response()->json([
            'message' => 'Payment initiated successfully',
            'payment' => new PaymentResource($payment),
            'payment_link' => $wompiResult['payment_link'],
        ], 201);
    }

    public function show(Payment $payment): JsonResponse
    {
        if ($payment->serviceRequest->user_id !== auth()->id() && !auth()->user()->isAdmin()) {
            return response()->json(['error' => 'Unauthorized'], 403);
        }

        return response()->json(new PaymentResource($payment));
    }

    public function callback(Request $request): JsonResponse
    {
        $request->validate([
            'transaction_id' => 'required|string',
            'status' => 'required|string',
        ]);

        $payment = Payment::where('transaction_id', $request->transaction_id)->first();

        if (!$payment) {
            return response()->json(['error' => 'Payment not found'], 404);
        }

        $status = match ($request->status) {
            'APPROVED' => Payment::STATUS_COMPLETED,
            'REJECTED', 'FAILED' => Payment::STATUS_FAILED,
            'REFUNDED' => Payment::STATUS_REFUNDED,
            default => Payment::STATUS_PENDING,
        };

        $payment->update(['status' => $status]);

        return response()->json(['message' => 'Payment status updated']);
    }
}
