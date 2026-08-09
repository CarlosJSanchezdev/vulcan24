<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class StoreRateRequest extends FormRequest
{
    public function authorize(): bool
    {
        return auth()->user() && auth()->user()->role === 'admin';
    }

    public function rules(): array
    {
        return [
            'service_id' => 'required|integer|exists:services,id',
            'base_price' => 'required|numeric|min:0|max:999999.99',
            'per_km_price' => 'nullable|numeric|min:0|max:999999.99',
            'per_hour_price' => 'nullable|numeric|min:0|max:999999.99',
            'night_surcharge_pct' => 'nullable|numeric|min:0|max:100',
            'weekend_surcharge_pct' => 'nullable|numeric|min:0|max:100',
            'active' => 'nullable|boolean',
            'effective_from' => 'nullable|date',
        ];
    }

    public function messages(): array
    {
        return [
            'service_id.required' => 'Debes seleccionar un servicio',
            'service_id.exists' => 'El servicio seleccionado no existe',
            'base_price.required' => 'El precio base es obligatorio',
            'base_price.numeric' => 'El precio base debe ser un número',
            'base_price.min' => 'El precio base no puede ser negativo',
            'per_km_price.numeric' => 'El recargo por km debe ser un número',
            'per_hour_price.numeric' => 'El recargo por hora debe ser un número',
            'night_surcharge_pct.max' => 'El recargo nocturno no puede superar el 100%',
            'weekend_surcharge_pct.max' => 'El recargo de fin de semana no puede superar el 100%',
        ];
    }
}
