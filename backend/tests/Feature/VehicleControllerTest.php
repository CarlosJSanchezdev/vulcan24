<?php

namespace Tests\Feature;

use App\Models\User;
use App\Models\Vehicle;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class VehicleControllerTest extends TestCase
{
    use RefreshDatabase;

    private User $user;
    private string $token;

    protected function setUp(): void
    {
        parent::setUp();
        $this->user = User::factory()->client()->create();
        $this->token = auth('api')->login($this->user);
    }

    public function test_user_can_list_own_vehicles(): void
    {
        Vehicle::factory()->count(3)->create(['user_id' => $this->user->id]);
        Vehicle::factory()->count(2)->create();

        $response = $this->withHeader('Authorization', "Bearer $this->token")
            ->getJson('/api/vehicles');

        $response->assertStatus(200)
            ->assertJsonCount(3, 'data');
    }

    public function test_user_can_create_vehicle(): void
    {
        $response = $this->withHeader('Authorization', "Bearer $this->token")
            ->postJson('/api/vehicles', [
                'brand' => 'Toyota',
                'model' => 'Corolla',
                'year' => 2022,
                'plate' => 'ABC123',
                'fuel_type' => 'gasoline',
                'vehicle_type' => 'car',
            ]);

        $response->assertStatus(201)
            ->assertJsonStructure([
                'data' => [
                    'id',
                    'brand',
                    'model',
                    'year',
                    'plate',
                ],
            ]);

        $this->assertDatabaseHas('vehicles', [
            'plate' => 'ABC123',
            'user_id' => $this->user->id,
        ]);
    }

    public function test_user_cannot_create_vehicle_with_invalid_data(): void
    {
        $response = $this->withHeader('Authorization', "Bearer $this->token")
            ->postJson('/api/vehicles', [
                'brand' => 'Toyota',
                'model' => 'Corolla',
            ]);

        $response->assertStatus(422);
    }

    public function test_user_can_show_own_vehicle(): void
    {
        $vehicle = Vehicle::factory()->create(['user_id' => $this->user->id]);

        $response = $this->withHeader('Authorization', "Bearer $this->token")
            ->getJson("/api/vehicles/{$vehicle->id}");

        $response->assertStatus(200)
            ->assertJsonFragment(['id' => $vehicle->id]);
    }

    public function test_user_cannot_show_other_user_vehicle(): void
    {
        $otherVehicle = Vehicle::factory()->create();

        $response = $this->withHeader('Authorization', "Bearer $this->token")
            ->getJson("/api/vehicles/{$otherVehicle->id}");

        $response->assertStatus(403);
    }

    public function test_user_can_update_own_vehicle(): void
    {
        $vehicle = Vehicle::factory()->create(['user_id' => $this->user->id]);

        $response = $this->withHeader('Authorization', "Bearer $this->token")
            ->putJson("/api/vehicles/{$vehicle->id}", [
                'brand' => 'Honda',
                'model' => 'Civic',
                'year' => 2023,
                'plate' => 'XYZ789',
                'fuel_type' => 'gasoline',
                'vehicle_type' => 'car',
            ]);

        $response->assertStatus(200);
        $this->assertDatabaseHas('vehicles', [
            'id' => $vehicle->id,
            'brand' => 'Honda',
        ]);
    }

    public function test_user_cannot_update_other_user_vehicle(): void
    {
        $otherVehicle = Vehicle::factory()->create();

        $response = $this->withHeader('Authorization', "Bearer $this->token")
            ->putJson("/api/vehicles/{$otherVehicle->id}", [
                'brand' => 'Honda',
            ]);

        $response->assertStatus(403);
    }

    public function test_user_can_delete_own_vehicle(): void
    {
        $vehicle = Vehicle::factory()->create(['user_id' => $this->user->id]);

        $response = $this->withHeader('Authorization', "Bearer $this->token")
            ->deleteJson("/api/vehicles/{$vehicle->id}");

        $response->assertStatus(204);
        $this->assertDatabaseMissing('vehicles', ['id' => $vehicle->id]);
    }

    public function test_user_cannot_delete_other_user_vehicle(): void
    {
        $otherVehicle = Vehicle::factory()->create();

        $response = $this->withHeader('Authorization', "Bearer $this->token")
            ->deleteJson("/api/vehicles/{$otherVehicle->id}");

        $response->assertStatus(403);
    }

    public function test_unauthenticated_user_cannot_access_vehicles(): void
    {
        $response = $this->getJson('/api/vehicles');
        $response->assertStatus(401);
    }
}
