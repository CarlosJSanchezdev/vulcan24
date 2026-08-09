<?php

namespace Database\Factories;

use App\Models\Payment;
use App\Models\ServiceRequest;
use Illuminate\Database\Eloquent\Factories\Factory;

class PaymentFactory extends Factory
{
    protected $model = Payment::class;

    public function definition(): array
    {
        $methods = [
            Payment::METHOD_PSE,
            Payment::METHOD_CREDIT_CARD,
            Payment::METHOD_DEBIT_CARD,
            Payment::METHOD_NEQUI,
            Payment::METHOD_DAVIPLATA,
            Payment::METHOD_CASH,
        ];

        return [
            'service_request_id' => ServiceRequest::factory()->finished(),
            'method' => fake()->randomElement($methods),
            'amount' => fake()->randomElement([25000, 35000, 50000, 80000, 120000]),
            'status' => Payment::STATUS_PENDING,
            'transaction_id' => 'TXN-' . fake()->numerify('##########'),
            'payment_gateway' => 'wompi',
            'payment_link' => 'https://sandbox.wompi.co/p/' . fake()->uuid(),
        ];
    }

    public function completed(): static
    {
        return $this->state(fn (array $attributes) => [
            'status' => Payment::STATUS_COMPLETED,
        ]);
    }

    public function failed(): static
    {
        return $this->state(fn (array $attributes) => [
            'status' => Payment::STATUS_FAILED,
        ]);
    }
}
