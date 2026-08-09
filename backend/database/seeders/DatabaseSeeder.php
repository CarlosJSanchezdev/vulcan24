<?php

namespace Database\Seeders;

use App\Models\User;
use App\Models\Vehicle;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Hash;

class DatabaseSeeder extends Seeder
{
    public function run(): void
    {
        $admin = User::create([
            'name' => 'Administrador',
            'email' => 'admin@roadassist.co',
            'password' => Hash::make('password'),
            'phone' => '+573001234567',
            'role' => 'admin',
        ]);

        $client = User::create([
            'name' => 'Carlos Sánchez',
            'email' => 'carlos@example.com',
            'password' => Hash::make('password'),
            'phone' => '+573001234568',
            'role' => 'client',
        ]);

        Vehicle::create([
            'user_id' => $client->id,
            'brand' => 'Toyota',
            'model' => 'Corolla',
            'year' => 2022,
            'plate' => 'ABC123',
            'fuel_type' => 'gasoline',
            'vehicle_type' => 'car',
        ]);

        $technician = User::create([
            'name' => 'Juan Técnico',
            'email' => 'juan@roadassist.co',
            'password' => Hash::make('password'),
            'phone' => '+573001234569',
            'role' => 'technician',
        ]);

        $technician->technician()->create([
            'specialty' => 'Mecánica general',
            'availability' => true,
            'latitude' => 4.7110,
            'longitude' => -74.0721,
            'rating' => 4.5,
        ]);

        $this->call([
            ServiceSeeder::class,
        ]);
    }
}
