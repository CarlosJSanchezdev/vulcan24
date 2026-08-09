<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\StoreServiceRequestRequest;
use App\Http\Requests\UpdateServiceRequestRequest;
use App\Http\Resources\ServiceRequestResource;
use App\Models\ServiceRequest;
use App\Services\FCMService;
use App\Services\TechnicianAssignmentService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Support\Facades\DB;

class ServiceRequestController extends Controller
{
    public function __construct(
        private TechnicianAssignmentService $assignmentService,
        private FCMService $fcmService
    ) {}

    public function index(): AnonymousResourceCollection
    {
        $user = auth()->user();

        if ($user->isClient()) {
            $requests = ServiceRequest::where('user_id', $user->id)
                ->with(['vehicle', 'service', 'technician'])
                ->orderBy('id', 'desc')
                ->get();
        } elseif ($user->isTechnician()) {
            $technicianId = $user->technician->id;
            $requests = ServiceRequest::where(function ($query) use ($technicianId) {
                $query->where('technician_id', $technicianId)
                      ->orWhere(function ($q) {
                          $q->whereNull('technician_id')
                            ->where('status', ServiceRequest::STATUS_PENDING);
                      });
            })
            ->with(['vehicle', 'service', 'user', 'technician'])
            ->orderBy('id', 'desc')
            ->get();
        } elseif ($user->isAdmin()) {
            $requests = ServiceRequest::with(['vehicle', 'service', 'technician', 'user'])
                ->orderBy('id', 'desc')
                ->get();
        } else {
            $requests = collect();
        }

        return ServiceRequestResource::collection($requests);
    }

    public function store(StoreServiceRequestRequest $request): JsonResponse
    {
        $data = $request->validated();
        $data['user_id'] = auth()->id();
        $data['status'] = ServiceRequest::STATUS_PENDING;

        $serviceRequest = ServiceRequest::create($data);

        return response()->json([
            'message' => 'Service request created successfully',
            'request' => new ServiceRequestResource($serviceRequest->load(['vehicle', 'service', 'technician'])),
        ], 201);
    }

    public function show(ServiceRequest $serviceRequest): JsonResponse
    {
        $user = auth()->user();

        if ($user->isClient() && $serviceRequest->user_id !== $user->id) {
            return response()->json(['error' => 'Unauthorized'], 403);
        }

        if ($user->isTechnician() && $serviceRequest->technician_id !== $user->technician->id) {
            return response()->json(['error' => 'Unauthorized'], 403);
        }

        return response()->json(new ServiceRequestResource($serviceRequest->load(['vehicle', 'service', 'technician', 'user', 'evidences', 'payment'])));
    }

    public function update(UpdateServiceRequestRequest $request, ServiceRequest $serviceRequest): JsonResponse
    {
        $user = auth()->user();
        $data = $request->validated();

        if ($user->isTechnician()) {
            if (isset($data['status'])) {
                $allowedStatuses = [
                    ServiceRequest::STATUS_ON_WAY,
                    ServiceRequest::STATUS_ON_SITE,
                    ServiceRequest::STATUS_IN_PROGRESS,
                    ServiceRequest::STATUS_FINISHED,
                ];
                if (!in_array($data['status'], $allowedStatuses)) {
                    return response()->json(['error' => 'Invalid status transition'], 422);
                }
            }
        }

        $serviceRequest->update($data);

        if (isset($data['status'])) {
            $this->fcmService->notifyServiceStatusChanged(
                $serviceRequest->user,
                $serviceRequest->id,
                $data['status']
            );

            if ($data['status'] === ServiceRequest::STATUS_FINISHED && !$serviceRequest->finished_at) {
                $serviceRequest->update(['finished_at' => now()]);
                if ($serviceRequest->technician_id) {
                    $this->assignmentService->releaseTechnician($serviceRequest->technician_id);
                }
            }
        }

        return response()->json([
            'message' => 'Service request updated successfully',
            'request' => new ServiceRequestResource($serviceRequest->load(['vehicle', 'service', 'technician'])),
        ]);
    }

    public function accept(Request $request, ServiceRequest $serviceRequest): JsonResponse
    {
        $user = $request->user('api');

        if (!$user || !$user->isTechnician()) {
            return response()->json(['error' => 'Only technicians can accept requests'], 403);
        }

        $technician = $user->technician;

        if (!$technician || !$technician->availability) {
            return response()->json(['error' => 'You are not available'], 422);
        }

        if ($serviceRequest->status !== ServiceRequest::STATUS_PENDING) {
            return response()->json(['error' => 'Request is not available'], 422);
        }

        if ($serviceRequest->technician_id !== null) {
            return response()->json(['error' => 'Request already has a technician assigned'], 422);
        }

        DB::transaction(function () use ($serviceRequest, $technician) {
            $fresh = ServiceRequest::lockForUpdate()->findOrFail($serviceRequest->id);
            if ($fresh->status !== ServiceRequest::STATUS_PENDING || $fresh->technician_id !== null) {
                abort(422, 'Request no longer available');
            }
            $fresh->update([
                'technician_id' => $technician->id,
                'status' => ServiceRequest::STATUS_ASSIGNED,
            ]);
            $technician->update(['availability' => false]);
        });

        $this->fcmService->notifyServiceRequestAssigned(
            $serviceRequest->user,
            $serviceRequest->id,
            $technician->user->name ?? 'Técnico'
        );

        return response()->json([
            'message' => 'Request accepted successfully',
            'request' => new ServiceRequestResource($serviceRequest->fresh()->load(['vehicle', 'service', 'technician'])),
        ]);
    }

    public function destroy(ServiceRequest $serviceRequest): JsonResponse
    {
        if (!auth()->user()->isAdmin()) {
            return response()->json(['error' => 'Unauthorized'], 403);
        }

        $serviceRequest->delete();

        return response()->json(['message' => 'Service request deleted successfully']);
    }
}
