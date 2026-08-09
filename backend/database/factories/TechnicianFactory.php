<?php

namespace Database\Factories;

use App\Models\Technician;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

class TechnicianFactory extends Factory
{
    protected $model = Technician::class;

    public function definition(): array
    {
        $specialties = ['mechanic', 'electrician', 'towtruck', 'tire_specialist', 'battery_specialist'];
        $centers = ['center_1', 'center_2', 'center_3'];

        return [
            'user_id' => User::factory()->technician(),
            'specialty' => fake()->randomElement($specialties),
            'availability' => true,
            'latitude' => fake()->latitude(4.0, 5.0),
            'longitude' => fake()->longitude(-74.0, -73.0),
            'rating' => fake()->randomFloat(2, 3.5, 5.0),
            'service_center_id' => null,
        ];
    }

    public function unavailable(): static
    {
        return $this->state(fn (array $attributes) => [
            'availability' => false,
        ]);
    }

    public function withLocation(float $lat, float $lng): static
    {
        return $this->state(fn (array $attributes) => [
            'latitude' => $lat,
            'longitude' => $lng,
        ]);
    }
}
