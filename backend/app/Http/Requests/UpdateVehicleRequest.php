<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class UpdateVehicleRequest extends FormRequest
{
    public function authorize(): bool
    {
        $vehicle = $this->route('vehicle');
        return $vehicle !== null && $vehicle->user_id === $this->user()?->id;
    }

    public function rules(): array
    {
        return [
            'brand' => 'sometimes|string|max:100',
            'model' => 'sometimes|string|max:100',
            'year' => 'sometimes|integer|min:1900|max:' . (date('Y') + 1),
            'plate' => 'sometimes|string|max:20|unique:vehicles,plate,' . $this->route('vehicle')->id,
            'fuel_type' => 'sometimes|in:gasoline,electric,hybrid',
            'vehicle_type' => 'sometimes|in:car,motorcycle',
        ];
    }
}
