<?php

namespace Tests\Feature;

use App\Models\User;
use App\Models\ServiceRequest;
use App\Models\Payment;
use App\Models\Service;
use App\Models\Vehicle;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class PaymentControllerTest extends TestCase
{
    use RefreshDatabase;

    private User $client;
    private string $clientToken;

    protected function setUp(): void
    {
        parent::setUp();
        $this->client = User::factory()->client()->create();
        $this->clientToken = auth('api')->login($this->client);
    }

    public function test_user_can_show_own_payment(): void
    {
        $request = ServiceRequest::factory()->finished()->create([
            'user_id' => $this->client->id,
        ]);
        $payment = Payment::factory()->create([
            'service_request_id' => $request->id,
        ]);

        $response = $this->withHeader('Authorization', "Bearer $this->clientToken")
            ->getJson("/api/payments/{$payment->id}");

        $response->assertStatus(200)
            ->assertJsonFragment(['id' => $payment->id]);
    }

    public function test_user_cannot_show_other_user_payment(): void
    {
        $otherRequest = ServiceRequest::factory()->finished()->create();
        $payment = Payment::factory()->create([
            'service_request_id' => $otherRequest->id,
        ]);

        $response = $this->withHeader('Authorization', "Bearer $this->clientToken")
            ->getJson("/api/payments/{$payment->id}");

        $response->assertStatus(403);
    }

    public function test_unauthenticated_user_cannot_access_payments(): void
    {
        $response = $this->getJson('/api/payments/1');
        $response->assertStatus(401);
    }

    public function test_payment_callback_updates_status(): void
    {
        $request = ServiceRequest::factory()->finished()->create();
        $payment = Payment::factory()->create([
            'service_request_id' => $request->id,
            'transaction_id' => 'TXN-12345678',
        ]);

        $response = $this->postJson('/api/payments/callback', [
            'transaction_id' => 'TXN-12345678',
            'status' => 'APPROVED',
        ]);

        $response->assertStatus(200);
        $this->assertDatabaseHas('payments', [
            'id' => $payment->id,
            'status' => 'completed',
        ]);
    }

    public function test_payment_callback_with_failed_status(): void
    {
        $request = ServiceRequest::factory()->finished()->create();
        $payment = Payment::factory()->create([
            'service_request_id' => $request->id,
            'transaction_id' => 'TXN-87654321',
        ]);

        $response = $this->postJson('/api/payments/callback', [
            'transaction_id' => 'TXN-87654321',
            'status' => 'REJECTED',
        ]);

        $response->assertStatus(200);
        $this->assertDatabaseHas('payments', [
            'id' => $payment->id,
            'status' => 'failed',
        ]);
    }

    public function test_payment_callback_returns_404_for_unknown_transaction(): void
    {
        $response = $this->postJson('/api/payments/callback', [
            'transaction_id' => 'UNKNOWN-TXN',
            'status' => 'APPROVED',
        ]);

        $response->assertStatus(404);
    }
}
