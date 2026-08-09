<?php

namespace Database\Factories;

use App\Models\ServiceRequest;
use App\Models\User;
use App\Models\Vehicle;
use App\Models\Service;
use App\Models\Technician;
use Illuminate\Database\Eloquent\Factories\Factory;

class ServiceRequestFactory extends Factory
{
    protected $model = ServiceRequest::class;

    public function definition(): array
    {
        return [
            'user_id' => User::factory()->client(),
            'vehicle_id' => Vehicle::factory(),
            'service_id' => Service::factory(),
            'technician_id' => null,
            'latitude' => fake()->latitude(4.0, 5.0),
            'longitude' => fake()->longitude(-74.0, -73.0),
            'status' => ServiceRequest::STATUS_PENDING,
            'notes' => fake()->optional()->sentence(),
            'total_price' => null,
            'scheduled_at' => null,
            'finished_at' => null,
        ];
    }

    public function assigned(): static
    {
        return $this->state(fn (array $attributes) => [
            'technician_id' => Technician::factory(),
            'status' => ServiceRequest::STATUS_ASSIGNED,
        ]);
    }

    public function inProgress(): static
    {
        return $this->state(fn (array $attributes) => [
            'technician_id' => Technician::factory(),
            'status' => ServiceRequest::STATUS_IN_PROGRESS,
        ]);
    }

    public function finished(): static
    {
        return $this->state(fn (array $attributes) => [
            'technician_id' => Technician::factory(),
            'status' => ServiceRequest::STATUS_FINISHED,
            'total_price' => fake()->randomElement([25000, 35000, 50000, 80000, 120000]),
            'finished_at' => now(),
        ]);
    }

    public function cancelled(): static
    {
        return $this->state(fn (array $attributes) => [
            'status' => ServiceRequest::STATUS_CANCELLED,
        ]);
    }
}
