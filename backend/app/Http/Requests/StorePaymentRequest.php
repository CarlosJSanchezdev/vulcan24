<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class StorePaymentRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'service_request_id' => [
                'required',
                Rule::exists('service_requests', 'id')->where('user_id', $this->user()?->id),
            ],
            'method' => 'required|in:pse,debit_card,credit_card,nequi,daviplata,cash',
            'payment_gateway' => 'nullable|string|in:wompi,mercadopago',
        ];
    }
}
