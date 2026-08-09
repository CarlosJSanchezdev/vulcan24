<?php

namespace Tests\Feature;

use App\Models\User;
use App\Models\Service;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class ServiceControllerTest extends TestCase
{
    use RefreshDatabase;

    private User $client;
    private User $admin;
    private string $clientToken;
    private string $adminToken;

    protected function setUp(): void
    {
        parent::setUp();
        $this->client = User::factory()->client()->create();
        $this->admin = User::factory()->admin()->create();
        $this->clientToken = auth('api')->login($this->client);
        $this->adminToken = auth('api')->login($this->admin);
    }

    public function test_authenticated_user_can_list_services(): void
    {
        Service::factory()->count(3)->create();

        $response = $this->withHeader('Authorization', "Bearer $this->clientToken")
            ->getJson('/api/services');

        $response->assertStatus(200)
            ->assertJsonStructure([
                'data' => [
                    '*' => [
                        'id',
                        'name',
                        'description',
                        'base_price',
                        'duration_minutes',
                        'is_active',
                    ],
                ],
            ]);
    }

    public function test_user_can_show_service(): void
    {
        $service = Service::factory()->create();

        $response = $this->withHeader('Authorization', "Bearer $this->clientToken")
            ->getJson("/api/services/{$service->id}");

        $response->assertStatus(200)
            ->assertJsonFragment(['id' => $service->id]);
    }

    public function test_admin_can_create_service(): void
    {
        $response = $this->withHeader('Authorization', "Bearer $this->adminToken")
            ->postJson('/api/services', [
                'name' => 'New Service',
                'description' => 'A new test service',
                'base_price' => 50000,
                'duration_minutes' => 30,
                'is_active' => true,
            ]);

        $response->assertStatus(201);
        $this->assertDatabaseHas('services', ['name' => 'New Service']);
    }

    public function test_client_cannot_create_service(): void
    {
        $response = $this->withHeader('Authorization', "Bearer $this->clientToken")
            ->postJson('/api/services', [
                'name' => 'New Service',
                'description' => 'A new test service',
                'base_price' => 50000,
                'duration_minutes' => 30,
            ]);

        $response->assertStatus(403);
    }

    public function test_admin_can_update_service(): void
    {
        $service = Service::factory()->create(['name' => 'Old Name']);

        $response = $this->withHeader('Authorization', "Bearer $this->adminToken")
            ->putJson("/api/services/{$service->id}", [
                'name' => 'Updated Name',
                'description' => 'Updated description',
                'base_price' => 60000,
                'duration_minutes' => 45,
                'is_active' => true,
            ]);

        $response->assertStatus(200);
        $this->assertDatabaseHas('services', ['name' => 'Updated Name']);
    }

    public function test_client_cannot_update_service(): void
    {
        $service = Service::factory()->create();

        $response = $this->withHeader('Authorization', "Bearer $this->clientToken")
            ->putJson("/api/services/{$service->id}", [
                'name' => 'Hacked Name',
            ]);

        $response->assertStatus(403);
    }

    public function test_admin_can_delete_service(): void
    {
        $service = Service::factory()->create();

        $response = $this->withHeader('Authorization', "Bearer $this->adminToken")
            ->deleteJson("/api/services/{$service->id}");

        $response->assertStatus(204);
        $this->assertDatabaseMissing('services', ['id' => $service->id]);
    }

    public function test_client_cannot_delete_service(): void
    {
        $service = Service::factory()->create();

        $response = $this->withHeader('Authorization', "Bearer $this->clientToken")
            ->deleteJson("/api/services/{$service->id}");

        $response->assertStatus(403);
    }

    public function test_unauthenticated_user_cannot_access_services(): void
    {
        $response = $this->getJson('/api/services');
        $response->assertStatus(401);
    }
}
