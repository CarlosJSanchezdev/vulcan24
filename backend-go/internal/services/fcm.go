package services

import (
	"bytes"
	"context"
	"encoding/json"
	"net/http"
	"time"

	"gorm.io/gorm"

	"github.com/roadassist/backend/internal/models"
)

// DefaultFCMURL — endpoint legacy de FCM (paridad FCMService::$apiUrl).
const DefaultFCMURL = "https://fcm.googleapis.com/fcm/send"

// FCMNotifier implementa Notifier con envío real a FCM.
// Paridad de App\Services\FCMService: `Authorization: key=<server key>`,
// payload `to` + `notification{title,body,sound}` + `data` + `priority: high`.
// Envío SINCRÓNICO (igual que Laravel): el handler espera el resultado.
type FCMNotifier struct {
	db        *gorm.DB
	serverKey string
	baseURL   string
	client    *http.Client
}

var _ Notifier = (*FCMNotifier)(nil)

func NewFCMNotifier(db *gorm.DB, serverKey string) *FCMNotifier {
	return &FCMNotifier{
		db:        db,
		serverKey: serverKey,
		baseURL:   DefaultFCMURL,
		client:    &http.Client{Timeout: 5 * time.Second},
	}
}

// WithEndpoint permite apuntar a un servidor de pruebas (httptest).
func (f *FCMNotifier) WithEndpoint(baseURL string, client *http.Client) *FCMNotifier {
	f.baseURL = baseURL
	if client != nil {
		f.client = client
	}
	return f
}

// NotifyServiceRequestAssigned — paridad notifyServiceRequestAssigned.
func (f *FCMNotifier) NotifyServiceRequestAssigned(ctx context.Context, clientUserID, requestID int64, technicianName string) {
	u := f.loadUser(ctx, clientUserID)
	f.send(ctx, u, "Técnico asignado",
		technicianName+" ha sido asignado a tu solicitud",
		map[string]any{"request_id": requestID, "type": "request_assigned"})
}

// NotifyServiceStatusChanged — paridad notifyServiceStatusChanged
// (mapa de mensajes + fallback "Estado actualizado: {status}").
func (f *FCMNotifier) NotifyServiceStatusChanged(ctx context.Context, clientUserID, requestID int64, status string) {
	message, ok := StatusMessages()[status]
	if !ok {
		message = "Estado actualizado: " + status
	}
	u := f.loadUser(ctx, clientUserID)
	f.send(ctx, u, "Actualización de servicio", message,
		map[string]any{"request_id": requestID, "type": "status_changed"})
}

// NotifyTechnicianNewRequest — paridad notifyTechnicianNewRequest.
// No entra en la interfaz Notifier porque el controller actual no la invoca
// (el técnico ve pendientes por polling), pero se conserva por paridad.
func (f *FCMNotifier) NotifyTechnicianNewRequest(ctx context.Context, technicianUserID, requestID int64, serviceName string) {
	u := f.loadUser(ctx, technicianUserID)
	f.send(ctx, u, "Nueva solicitud",
		"Nueva solicitud de "+serviceName,
		map[string]any{"request_id": requestID, "type": "new_request"})
}

func (f *FCMNotifier) loadUser(ctx context.Context, userID int64) *models.User {
	var u models.User
	if err := f.db.WithContext(ctx).First(&u, userID).Error; err != nil {
		return nil
	}
	return &u
}

// send — POST al endpoint legacy. Devuelve false sin token, sin server key o
// ante cualquier error (paridad del bool de sendNotification).
func (f *FCMNotifier) send(ctx context.Context, user *models.User, title, body string, data map[string]any) bool {
	if user == nil || user.FCMToken == nil || *user.FCMToken == "" {
		return false
	}
	// Dev local sin credencial: no se golpea la red (equivalente observable:
	// con key vacía FCM responde 401 y el método devolvería false).
	if f.serverKey == "" {
		return false
	}

	payload := map[string]any{
		"to": *user.FCMToken,
		"notification": map[string]any{
			"title": title,
			"body":  body,
			"sound": "default",
		},
		"data":     data,
		"priority": "high",
	}
	bodyJSON, err := json.Marshal(payload)
	if err != nil {
		return false
	}

	req, err := http.NewRequestWithContext(ctx, http.MethodPost, f.baseURL, bytes.NewReader(bodyJSON))
	if err != nil {
		return false
	}
	req.Header.Set("Authorization", "key="+f.serverKey)
	req.Header.Set("Content-Type", "application/json")

	resp, err := f.client.Do(req)
	if err != nil {
		return false
	}
	defer resp.Body.Close()

	return resp.StatusCode >= 200 && resp.StatusCode < 300
}
