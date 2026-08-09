<?php

namespace App\Services;

use App\Models\Payment;
use App\Models\ServiceRequest;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Str;

class WompiService
{
    private string $publicKey;
    private string $privateKey;
    private string $currency;
    private bool $sandbox;

    public function __construct()
    {
        $this->publicKey = config('services.wompi.public_key', '');
        $this->privateKey = config('services.wompi.private_key', '');
        $this->currency = config('services.wompi.currency', 'COP');
        $this->sandbox = config('services.wompi.sandbox', true);
    }

    private function getBaseUrl(): string
    {
        return $this->sandbox
            ? 'https://sandbox.wompi.co/v1'
            : 'https://production.wompi.co/v1';
    }

    public function createPayment(ServiceRequest $request, string $method): array
    {
        $acceptanceToken = $this->getAcceptanceToken();
        $reference = 'REQ-' . $request->id . '-' . Str::random(8);

        $payload = [
            'amount' => (int) ($request->total_price * 100),
            'currency' => $this->currency,
            'reference' => $reference,
            'customer_email' => $request->user->email,
            'payment_method' => [
                'type' => $this->mapPaymentMethod($method),
            ],
            'acceptance_token' => $acceptanceToken,
            'redirect_url' => config('app.url') . '/payments/callback',
        ];

        try {
            $response = Http::withToken($this->privateKey)
                ->post($this->getBaseUrl() . '/payment_links', $payload);

            if ($response->successful()) {
                $data = $response->json();
                return [
                    'success' => true,
                    'payment_link' => $data['data']['redirect_url'] ?? null,
                    'reference' => $reference,
                ];
            }

            return [
                'success' => false,
                'error' => $response->json()['error']['message'] ?? 'Payment creation failed',
            ];
        } catch (\Exception $e) {
            return [
                'success' => false,
                'error' => $e->getMessage(),
            ];
        }
    }

    public function getAcceptanceToken(): string
    {
        try {
            $response = Http::get($this->getBaseUrl() . '/merchants/' . $this->publicKey);
            if ($response->successful()) {
                return $response->json()['data']['presigned_acceptance']['acceptance_token'];
            }
        } catch (\Exception $e) {
            return '';
        }
        return '';
    }

    private function mapPaymentMethod(string $method): string
    {
        return match ($method) {
            'pse' => 'PSE',
            'credit_card' => 'CARD',
            'debit_card' => 'CARD',
            'nequi' => 'Nequi',
            'daviplata' => 'Daviplata',
            default => 'CARD',
        };
    }

    public function getStatus(string $transactionId): ?string
    {
        try {
            $response = Http::withToken($this->privateKey)
                ->get($this->getBaseUrl() . '/transactions/' . $transactionId);

            if ($response->successful()) {
                return $response->json()['data']['status'];
            }
        } catch (\Exception $e) {
            return null;
        }
        return null;
    }
}
