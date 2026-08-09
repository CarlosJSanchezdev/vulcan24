<?php

namespace Tests\Feature;

use App\Models\User;
use App\Models\Technician;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class TechnicianControllerTest extends TestCase
{
    use RefreshDatabase;

    private User $client;
    private User $technicianUser;
    private Technician $technician;
    private string $clientToken;
    private string $technicianToken;

    protected function setUp(): void
    {
        parent::setUp();
        $this->client = User::factory()->client()->create();
        $this->technicianUser = User::factory()->technician()->create();
        $this->technician = Technician::factory()->create(['user_id' => $this->technicianUser->id]);
        $this->clientToken = auth('api')->login($this->client);
        $this->technicianToken = auth('api')->login($this->technicianUser);
    }

    public function test_authenticated_user_can_list_technicians(): void
    {
        Technician::factory()->count(3)->create();

        $response = $this->withHeader('Authorization', "Bearer $this->clientToken")
            ->getJson('/api/technicians');

        $response->assertStatus(200)
            ->assertJsonStructure([
                'data' => [
                    '*' => [
                        'id',
                        'specialty',
                        'availability',
                        'rating',
                        'user',
                    ],
                ],
            ]);
    }

    public function test_user_can_show_technician(): void
    {
        $response = $this->withHeader('Authorization', "Bearer $this->clientToken")
            ->getJson("/api/technicians/{$this->technician->id}");

        $response->assertStatus(200)
            ->assertJsonFragment(['id' => $this->technician->id]);
    }

    public function test_user_can_find_nearby_technicians(): void
    {
        Technician::factory()->create([
            'latitude' => 4.7110,
            'longitude' => -74.0721,
            'availability' => true,
        ]);
        Technician::factory()->create([
            'latitude' => 40.7128,
            'longitude' => -74.0060,
            'availability' => true,
        ]);

        $response = $this->withHeader('Authorization', "Bearer $this->clientToken")
            ->getJson('/api/technicians/nearby?latitude=4.7110&longitude=-74.0721&radius=10');

        $response->assertStatus(200);
        $data = $response->json('data');
        $this->assertLessThanOrEqual(count($data), 2);
    }

    public function test_technician_can_update_own_location(): void
    {
        $response = $this->withHeader('Authorization', "Bearer $this->technicianToken")
            ->putJson("/api/technicians/{$this->technician->id}/location", [
                'latitude' => 4.7500,
                'longitude' => -74.0500,
            ]);

        $response->assertStatus(200);
        $this->assertDatabaseHas('technicians', [
            'id' => $this->technician->id,
            'latitude' => '4.75000000',
            'longitude' => '-74.05000000',
        ]);
    }

    public function test_technician_can_update_own_availability(): void
    {
        $response = $this->withHeader('Authorization', "Bearer $this->technicianToken")
            ->putJson("/api/technicians/{$this->technician->id}/status", [
                'availability' => false,
            ]);

        $response->assertStatus(200);
        $this->assertDatabaseHas('technicians', [
            'id' => $this->technician->id,
            'availability' => false,
        ]);
    }

    public function test_client_cannot_update_technician_location(): void
    {
        $response = $this->withHeader('Authorization', "Bearer $this->clientToken")
            ->putJson("/api/technicians/{$this->technician->id}/location", [
                'latitude' => 4.7500,
                'longitude' => -74.0500,
            ]);

        $response->assertStatus(403);
    }

    public function test_unauthenticated_user_cannot_access_technicians(): void
    {
        $response = $this->getJson('/api/technicians');
        $response->assertStatus(401);
    }
}
