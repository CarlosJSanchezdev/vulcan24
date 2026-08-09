<?php

namespace Database\Factories;

use App\Models\Vehicle;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

class VehicleFactory extends Factory
{
    protected $model = Vehicle::class;

    public function definition(): array
    {
        $brands = ['Toyota', 'Honda', 'Ford', 'Chevrolet', 'Nissan', 'Volkswagen', 'BMW', 'Mercedes'];
        $models = ['Sedan', 'SUV', 'Pickup', 'Hatchback', 'Coupe', 'Van'];
        $fuelTypes = ['gasoline', 'electric', 'hybrid'];
        $vehicleTypes = ['car', 'motorcycle'];

        return [
            'user_id' => User::factory()->client(),
            'brand' => fake()->randomElement($brands),
            'model' => fake()->randomElement($models),
            'year' => fake()->numberBetween(2010, 2024),
            'plate' => strtoupper(fake()->lexify('???')) . fake()->numerify('###'),
            'fuel_type' => fake()->randomElement($fuelTypes),
            'vehicle_type' => fake()->randomElement($vehicleTypes),
        ];
    }
}
