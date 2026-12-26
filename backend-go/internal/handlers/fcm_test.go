package handlers_test

import (
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/roadassist/backend/internal/models"
	"github.com/roadassist/backend/internal/services"
)

// FCMNotifier — paridad con App\Services\FCMService: endpoint, header y payload.
func TestFCMNotifierPayloadParity(t *testing.T) {
	db, _ := newRouter(t)
	user, _ := seedUser(t, db, "Cliente FCM", "fcm@example.com", models.RoleClient)
	token := "device-token-123"
	db.Model(&models.User{}).Where("id = ?", user.ID).Update("fcm_token", token)

	type captured struct {
		Auth    string
		Payload map[string]any
	}
	got := make(chan captured, 4)
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		var payload map[string]any
		_ = json.NewDecoder(r.Body).Decode(&payload)
		got <- captured{Auth: r.Header.Get("Authorization"), Payload: payload}
		w.WriteHeader(http.StatusOK)
	}))
	defer srv.Close()

	n := services.NewFCMNotifier(db, "test-key").WithEndpoint(srv.URL, srv.Client())

	n.NotifyServiceRequestAssigned(context.Background(), user.ID, 42, "Juan Técnico")

	c := <-got
	if c.Auth != "key=test-key" {
		t.Fatalf("Authorization: %q", c.Auth)
	}
	if c.Payload["to"] != token || c.Payload["priority"] != "high" {
		t.Fatalf("payload base: %+v", c.Payload)
	}
	notif, _ := c.Payload["notification"].(map[string]any)
	if notif["title"] != "Técnico asignado" ||
		notif["body"] != "Juan Técnico ha sido asignado a tu solicitud" ||
		notif["sound"] != "default" {
		t.Fatalf("notification: %+v", notif)
	}
	data, _ := c.Payload["data"].(map[string]any)
	if data["type"] != "request_assigned" || data["request_id"] != float64(42) {
		t.Fatalf("data: %+v", data)
	}

	// status conocido + fallback de status desconocido
	n.NotifyServiceStatusChanged(context.Background(), user.ID, 42, "on_way")
	c = <-got
	notif, _ = c.Payload["notification"].(map[string]any)
	if notif["body"] != "El técnico está en camino" {
		t.Fatalf("status on_way: %+v", notif)
	}
	n.NotifyServiceStatusChanged(context.Background(), user.ID, 42, "weird")
	c = <-got
	notif, _ = c.Payload["notification"].(map[string]any)
	if notif["body"] != "Estado actualizado: weird" {
		t.Fatalf("status fallback: %+v", notif)
	}
}

// Sin fcm_token no se hace ninguna petición HTTP.
func TestFCMNotifierSkipsWithoutToken(t *testing.T) {
	db, _ := newRouter(t)
	user, _ := seedUser(t, db, "Sin Token", "fcm.none@example.com", models.RoleClient)

	calls := 0
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		calls++
		w.WriteHeader(http.StatusOK)
	}))
	defer srv.Close()

	n := services.NewFCMNotifier(db, "test-key").WithEndpoint(srv.URL, srv.Client())
	n.NotifyServiceRequestAssigned(context.Background(), user.ID, 1, "Técnico")

	if calls != 0 {
		t.Fatalf("no debe enviar sin fcm_token, llamadas=%d", calls)
	}
}
