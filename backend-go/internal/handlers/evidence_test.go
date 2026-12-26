package handlers_test

import (
	"encoding/base64"
	"fmt"
	"net/http"
	"testing"

	"gorm.io/gorm"

	"github.com/roadassist/backend/internal/models"
)

// assignedRequestFor crea técnico + solicitud asignada y devuelve la solicitud
// y el token del técnico (para probar POST /requests/{id}/evidences).
func assignedRequestFor(t *testing.T, db *gorm.DB, suffix string) (*models.ServiceRequest, string) {
	t.Helper()

	techUser, techToken := seedUser(t, db, "Tech "+suffix, "tech."+suffix+"@example.com", models.RoleTechnician)
	tech := models.Technician{UserID: techUser.ID, Availability: false}
	if err := db.Create(&tech).Error; err != nil {
		t.Fatalf("seed technician: %v", err)
	}

	client, _ := seedUser(t, db, "Cli "+suffix, "cli."+suffix+"@example.com", models.RoleClient)
	veh := seedVehicle(t, db, client.ID, "Kia", "Rio", 2021, "EV-"+suffix)
	svc := seedService(t, db, "Grúa", 150000)

	techID := tech.ID
	sr := models.ServiceRequest{
		UserID: client.ID, VehicleID: veh.ID, ServiceID: svc.ID, TechnicianID: &techID,
		Latitude: 9.14, Longitude: -79.72, Status: "assigned",
	}
	if err := db.Create(&sr).Error; err != nil {
		t.Fatalf("seed service_request: %v", err)
	}
	return &sr, techToken
}

func evidenceURL(id int64) string {
	return fmt.Sprintf("/api/requests/%d/evidences", id)
}

// S9: solo se aceptan data URLs de imagen y el contenido debe coincidir.
func TestEvidenceRejectsNonImageDataURL(t *testing.T) {
	db, h := newRouter(t)
	sr, token := assignedRequestFor(t, db, "plain")

	rec := doJSON(t, h, http.MethodPost, evidenceURL(sr.ID), map[string]any{
		"type":      "before",
		"file_path": "data:text/plain;base64,AAAA",
	}, token)

	if rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("data URL no-imagen esperaba 422, got %d: %s", rec.Code, rec.Body.String())
	}
}

func TestEvidenceRejectsFakeJPEG(t *testing.T) {
	db, h := newRouter(t)
	sr, token := assignedRequestFor(t, db, "fake")

	// Declara JPEG pero el contenido decodificado no lleva la firma JPEG.
	fake := "data:image/jpeg;base64," + base64.StdEncoding.EncodeToString([]byte("no soy una imagen"))
	rec := doJSON(t, h, http.MethodPost, evidenceURL(sr.ID), map[string]any{
		"type":      "before",
		"file_path": fake,
	}, token)

	if rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("JPEG falso esperaba 422, got %d: %s", rec.Code, rec.Body.String())
	}
}

func TestEvidenceAcceptsValidJPEG(t *testing.T) {
	db, h := newRouter(t)
	sr, token := assignedRequestFor(t, db, "valid")

	// Cabecera JPEG mínima válida (FF D8 FF) + relleno.
	jpeg := append([]byte{0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 'J', 'F', 'I', 'F', 0x00}, make([]byte, 64)...)
	dataURL := "data:image/jpeg;base64," + base64.StdEncoding.EncodeToString(jpeg)

	rec := doJSON(t, h, http.MethodPost, evidenceURL(sr.ID), map[string]any{
		"type":      "before",
		"file_path": dataURL,
		"notes":     "foto de prueba",
	}, token)

	if rec.Code != http.StatusCreated {
		t.Fatalf("JPEG válido esperaba 201, got %d: %s", rec.Code, rec.Body.String())
	}

	var count int64
	if err := db.Model(&models.Evidence{}).Where("service_request_id = ?", sr.ID).Count(&count).Error; err != nil {
		t.Fatalf("contando evidencias: %v", err)
	}
	if count != 1 {
		t.Fatalf("esperaba 1 evidencia, hay %d", count)
	}
}
