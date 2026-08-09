<?php

namespace Database\Factories;

use App\Models\Service;
use Illuminate\Database\Eloquent\Factories\Factory;

class ServiceFactory extends Factory
{
    protected $model = Service::class;

    public function definition(): array
    {
        $services = [
            ['name' => 'Reparación de pinchazos', 'description' => 'Reparación de neumáticos pinchados o dañados', 'base_price' => 25000, 'duration' => 30],
            ['name' => 'Cambio de llanta', 'description' => 'Cambio de neumático por repuesto o nuevo', 'base_price' => 35000, 'duration' => 20],
            ['name' => 'Paso de corriente', 'description' => 'Encendido de batería auxiliar', 'base_price' => 40000, 'duration' => 15],
            ['name' => 'Cambio de batería', 'description' => 'Instalación de batería nueva', 'base_price' => 120000, 'duration' => 25],
            ['name' => 'Diagnóstico rápido', 'description' => 'Revisión general del vehículo', 'base_price' => 30000, 'duration' => 45],
            ['name' => 'Mecánica ligera', 'description' => 'Reparaciones menores mecánicas', 'base_price' => 80000, 'duration' => 60],
            ['name' => 'Grúa', 'description' => 'Servicio de grúa para vehículo', 'base_price' => 100000, 'duration' => 45],
            ['name' => 'Mantenimiento preventivo', 'description' => 'Cambio de aceite y filtros', 'base_price' => 60000, 'duration' => 40],
        ];

        $service = fake()->randomElement($services);

        return [
            'name' => $service['name'],
            'description' => $service['description'],
            'base_price' => $service['base_price'],
            'duration_minutes' => $service['duration'],
            'is_active' => true,
        ];
    }

    public function inactive(): static
    {
        return $this->state(fn (array $attributes) => [
            'is_active' => false,
        ]);
    }
}
