<?php

namespace App\Services;

use App\Models\User;
use Illuminate\Support\Facades\Http;

class FCMService
{
    private string $serverKey;
    private string $apiUrl = 'https://fcm.googleapis.com/fcm/send';

    public function __construct()
    {
        $this->serverKey = config('services.fcm.server_key', '');
    }

    public function sendNotification(User $user, string $title, string $body, array $data = []): bool
    {
        if (empty($user->fcm_token)) {
            return false;
        }

        $payload = [
            'to' => $user->fcm_token,
            'notification' => [
                'title' => $title,
                'body' => $body,
                'sound' => 'default',
            ],
            'data' => $data,
            'priority' => 'high',
        ];

        try {
            $response = Http::withHeaders([
                'Authorization' => 'key=' . $this->serverKey,
                'Content-Type' => 'application/json',
            ])->post($this->apiUrl, $payload);

            return $response->successful();
        } catch (\Exception $e) {
            return false;
        }
    }

    public function notifyServiceRequestAssigned(User $client, int $requestId, string $technicianName): bool
    {
        return $this->sendNotification(
            $client,
            'Técnico asignado',
            "{$technicianName} ha sido asignado a tu solicitud",
            ['request_id' => $requestId, 'type' => 'request_assigned']
        );
    }

    public function notifyTechnicianNewRequest(User $technician, int $requestId, string $serviceName): bool
    {
        return $this->sendNotification(
            $technician,
            'Nueva solicitud',
            "Nueva solicitud de {$serviceName}",
            ['request_id' => $requestId, 'type' => 'new_request']
        );
    }

    public function notifyServiceStatusChanged(User $user, int $requestId, string $status): bool
    {
        $statusMessages = [
            'on_way' => 'El técnico está en camino',
            'on_site' => 'El técnico llegó al sitio',
            'in_progress' => 'El servicio ha comenzado',
            'finished' => 'El servicio ha sido completado',
        ];

        $message = $statusMessages[$status] ?? "Estado actualizado: {$status}";

        return $this->sendNotification(
            $user,
            'Actualización de servicio',
            $message,
            ['request_id' => $requestId, 'type' => 'status_changed']
        );
    }
}
