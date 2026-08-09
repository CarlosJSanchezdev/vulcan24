<?php

namespace Database\Seeders;

use App\Models\Rate;
use App\Models\Service;
use Illuminate\Database\Seeder;

class RateSeeder extends Seeder
{
    public function run(): void
    {
        $defaults = [
            'Cambio de batería' => ['base' => 80000, 'per_km' => 1500, 'per_hour' => 20000],
            'Reparación de pinchazos' => ['base' => 60000, 'per_km' => 1000, 'per_hour' => 15000],
            'Diagnóstico rápido' => ['base' => 40000, 'per_km' => 500, 'per_hour' => 10000],
            'Mecánica ligera' => ['base' => 100000, 'per_km' => 2000, 'per_hour' => 30000],
            'Mantenimiento preventivo' => ['base' => 120000, 'per_km' => 2000, 'per_hour' => 35000],
            'Paso de corriente' => ['base' => 50000, 'per_km' => 1000, 'per_hour' => 12000],
            'Grúa' => ['base' => 150000, 'per_km' => 3000, 'per_hour' => 40000],
        ];

        foreach ($defaults as $name => $price) {
            $service = Service::where('name', $name)->first();
            if (!$service) {
                continue;
            }

            Rate::updateOrCreate(
                ['service_id' => $service->id],
                [
                    'base_price' => $price['base'],
                    'per_km_price' => $price['per_km'],
                    'per_hour_price' => $price['per_hour'],
                    'night_surcharge_pct' => 25.0,
                    'weekend_surcharge_pct' => 15.0,
                    'active' => true,
                ]
            );
        }
    }
}
