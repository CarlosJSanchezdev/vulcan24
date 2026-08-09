<?php

namespace Tests\Feature;

use App\Models\User;
use App\Models\Service;
use App\Models\Vehicle;
use App\Models\ServiceRequest;
use App\Models\Technician;
use App\Models\Payment;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class ServiceRequestControllerTest extends TestCase
{
    use RefreshDatabase;

    private User $client;
    private User $technicianUser;
    private User $admin;
    private Service $service;
    private Vehicle $vehicle;
    private string $clientToken;
    private string $technicianToken;
    private string $adminToken;

    protected function setUp(): void
    {
        parent::setUp();
        $this->client = User::factory()->client()->create();
        $this->technicianUser = User::factory()->technician()->create();
        $this->admin = User::factory()->admin()->create();
        $this->service = Service::factory()->create();
        $this->vehicle = Vehicle::factory()->create(['user_id' => $this->client->id]);
        $this->clientToken = auth('api')->login($this->client);
        $this->technicianToken = auth('api')->login($this->technicianUser);
        $this->adminToken = auth('api')->login($this->admin);
    }

    public function test_client_can_create_service_request(): void
    {
        $response = $this->withHeader('Authorization', "Bearer $this->clientToken")
            ->postJson('/api/requests', [
                'vehicle_id' => $this->vehicle->id,
                'service_id' => $this->service->id,
                'latitude' => 4.7110,
                'longitude' => -74.0721,
                'notes' => 'Test notes',
            ]);

        $response->assertStatus(201)
            ->assertJsonStructure([
                'data' => [
                    'id',
                    'status',
                    'latitude',
                    'longitude',
                ],
            ]);

        $this->assertDatabaseHas('service_requests', [
            'user_id' => $this->client->id,
            'status' => 'pending',
        ]);
    }

    public function test_client_cannot_create_request_with_invalid_vehicle(): void
    {
        $response = $this->withHeader('Authorization', "Bearer $this->clientToken")
            ->postJson('/api/requests', [
                'vehicle_id' => 9999,
                'service_id' => $this->service->id,
                'latitude' => 4.7110,
                'longitude' => -74.0721,
            ]);

        $response->assertStatus(422);
    }

    public function test_client_can_list_own_requests(): void
    {
        ServiceRequest::factory()->count(2)->create(['user_id' => $this->client->id]);
        ServiceRequest::factory()->count(3)->create();

        $response = $this->withHeader('Authorization', "Bearer $this->clientToken")
            ->getJson('/api/requests');

        $response->assertStatus(200)
            ->assertJsonCount(2, 'data');
    }

    public function test_client_can_show_own_request(): void
    {
        $request = ServiceRequest::factory()->create(['user_id' => $this->client->id]);

        $response = $this->withHeader('Authorization', "Bearer $this->clientToken")
            ->getJson("/api/requests/{$request->id}");

        $response->assertStatus(200)
            ->assertJsonFragment(['id' => $request->id]);
    }

    public function test_client_cannot_show_other_user_request(): void
    {
        $otherRequest = ServiceRequest::factory()->create();

        $response = $this->withHeader('Authorization', "Bearer $this->clientToken")
            ->getJson("/api/requests/{$otherRequest->id}");

        $response->assertStatus(403);
    }

    public function test_technician_can_update_request_status(): void
    {
        $technician = Technician::factory()->create(['user_id' => $this->technicianUser->id]);
        $request = ServiceRequest::factory()->create([
            'technician_id' => $technician->id,
            'status' => 'assigned',
        ]);

        $response = $this->withHeader('Authorization', "Bearer $this->technicianToken")
            ->putJson("/api/requests/{$request->id}", [
                'status' => 'on_way',
            ]);

        $response->assertStatus(200);
        $this->assertDatabaseHas('service_requests', [
            'id' => $request->id,
            'status' => 'on_way',
        ]);
    }

    public function test_admin_can_list_all_requests(): void
    {
        ServiceRequest::factory()->count(5)->create();

        $response = $this->withHeader('Authorization', "Bearer $this->adminToken")
            ->getJson('/api/requests');

        $response->assertStatus(200);
        $this->assertGreaterThanOrEqual(5, count($response->json('data')));
    }

    public function test_client_can_cancel_pending_request(): void
    {
        $request = ServiceRequest::factory()->create([
            'user_id' => $this->client->id,
            'status' => 'pending',
        ]);

        $response = $this->withHeader('Authorization', "Bearer $this->clientToken")
            ->putJson("/api/requests/{$request->id}", [
                'status' => 'cancelled',
            ]);

        $response->assertStatus(200);
        $this->assertDatabaseHas('service_requests', [
            'id' => $request->id,
            'status' => 'cancelled',
        ]);
    }

    public function test_technician_can_accept_pending_request(): void
    {
        $techUser = User::factory()->technician()->create();
        $techToken = auth('api')->login($techUser);
        $technician = Technician::factory()->create([
            'user_id' => $techUser->id,
            'availability' => true,
        ]);
        $request = ServiceRequest::factory()->create([
            'status' => 'pending',
            'technician_id' => null,
        ]);

        $response = $this->withHeader('Authorization', "Bearer $techToken")
            ->postJson("/api/requests/{$request->id}/accept");

        $response->assertStatus(200);
        $this->assertDatabaseHas('service_requests', [
            'id' => $request->id,
            'technician_id' => $technician->id,
            'status' => 'assigned',
        ]);
        $this->assertDatabaseHas('technicians', [
            'id' => $technician->id,
            'availability' => false,
        ]);
    }

    public function test_technician_cannot_accept_unavailable_request(): void
    {
        $techUser = User::factory()->technician()->create();
        $techToken = auth('api')->login($techUser);
        $technician = Technician::factory()->create([
            'user_id' => $techUser->id,
            'availability' => true,
        ]);
        $request = ServiceRequest::factory()->create([
            'status' => 'assigned',
            'technician_id' => $technician->id,
        ]);

        $response = $this->withHeader('Authorization', "Bearer $techToken")
            ->postJson("/api/requests/{$request->id}/accept");

        $response->assertStatus(422);
    }

    public function test_unauthenticated_user_cannot_access_requests(): void
    {
        $response = $this->getJson('/api/requests');
        $response->assertStatus(401);
    }
}
