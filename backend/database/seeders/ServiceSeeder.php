<?php

namespace Database\Seeders;

use App\Models\Service;
use Illuminate\Database\Seeder;

class ServiceSeeder extends Seeder
{
    public function run(): void
    {
        $services = [
            [
                'name' => 'Reparación de pinchazos',
                'description' => 'Reparación de neumáticos pinchados o con fugas de aire',
                'base_price' => 25000,
                'duration_minutes' => 30,
            ],
            [
                'name' => 'Cambio de llanta',
                'description' => 'Reemplazo completo de llanta por una de repuesto',
                'base_price' => 35000,
                'duration_minutes' => 20,
            ],
            [
                'name' => 'Paso de corriente',
                'description' => 'Auxilio para arranque de batería descargada',
                'base_price' => 40000,
                'duration_minutes' => 15,
            ],
            [
                'name' => 'Cambio de batería',
                'description' => 'Reemplazo de batería descargada o defectuosa',
                'base_price' => 80000,
                'duration_minutes' => 25,
            ],
            [
                'name' => 'Diagnóstico rápido',
                'description' => 'Inspección y diagnóstico preliminar del vehículo',
                'base_price' => 30000,
                'duration_minutes' => 20,
            ],
            [
                'name' => 'Mecánica ligera',
                'description' => 'Reparaciones menores: filtros, bujías, correas',
                'base_price' => 50000,
                'duration_minutes' => 45,
            ],
            [
                'name' => 'Grúa',
                'description' => 'Transporte del vehículo al taller más cercano',
                'base_price' => 60000,
                'duration_minutes' => 60,
            ],
            [
                'name' => 'Mantenimiento preventivo',
                'description' => 'Cambio de aceite, filtro y revisión general',
                'base_price' => 75000,
                'duration_minutes' => 40,
            ],
        ];

        foreach ($services as $service) {
            Service::create($service);
        }
    }
}
