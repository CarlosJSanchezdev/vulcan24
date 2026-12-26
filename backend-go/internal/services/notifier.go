package services

import "context"

// Notifier abstrae las push a FCM. La implementación real es FCMNotifier
// (fcm.go); NoopNotifier queda para tests/entornos sin notificaciones.
// Paridad: ServiceRequestController llama $this->fcmService->... en update/accept.
type Notifier interface {
	NotifyServiceRequestAssigned(ctx context.Context, clientUserID int64, requestID int64, technicianName string)
	NotifyServiceStatusChanged(ctx context.Context, clientUserID int64, requestID int64, status string)
}

// NoopNotifier — implementación no-op para entornos/tests sin FCM.
type NoopNotifier struct{}

var _ Notifier = NoopNotifier{}

func (NoopNotifier) NotifyServiceRequestAssigned(context.Context, int64, int64, string) {}
func (NoopNotifier) NotifyServiceStatusChanged(context.Context, int64, int64, string)   {}

// StatusMessages — paridad exacta de FCMService::notifyServiceStatusChanged.
func StatusMessages() map[string]string {
	return map[string]string{
		"on_way":      "El técnico está en camino",
		"on_site":     "El técnico llegó al sitio",
		"in_progress": "El servicio ha comenzado",
		"finished":    "El servicio ha sido completado",
	}
}
