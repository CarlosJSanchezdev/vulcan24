<?php

namespace App\Http\Requests;

use App\Models\ServiceRequest;
use Illuminate\Foundation\Http\FormRequest;

class UpdateServiceRequestRequest extends FormRequest
{
    public function authorize(): bool
    {
        $user = $this->user();
        $serviceRequest = $this->route('serviceRequest');

        if (!$user || !$serviceRequest) {
            return false;
        }

        if ($user->isAdmin()) {
            return true;
        }

        if ($user->isClient() && $serviceRequest->user_id === $user->id) {
            return true;
        }

        if ($user->isTechnician() && $serviceRequest->technician_id === $user->technician?->id) {
            return true;
        }

        return false;
    }

    public function rules(): array
    {
        $user = $this->user();
        $serviceRequest = $this->route('serviceRequest');

        $rules = [
            'status' => 'sometimes|in:pending,assigned,on_way,on_site,in_progress,finished,cancelled',
            'technician_id' => 'sometimes|exists:technicians,id',
            'notes' => 'nullable|string',
            'total_price' => 'sometimes|numeric|min:0',
        ];

        if ($user && $user->isClient()) {
            $rules['status'] = 'sometimes|in:cancelled';
            unset($rules['technician_id'], $rules['total_price']);
        }

        if ($user && $user->isTechnician()) {
            $rules = ['status' => $rules['status']];
        }

        return $rules;
    }
}
