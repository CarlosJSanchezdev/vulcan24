package handlers_test

import (
	"net/http"
	"testing"

	"github.com/roadassist/backend/internal/models"
)

// Paridad con los tests `*_unauthenticated_*` de Laravel: todos los grupos
// protegidos responden 401 con {"message":"Unauthenticated."} sin token.
func TestUnauthenticatedEndpoints401(t *testing.T) {
	_, h := newRouter(t)

	cases := []struct {
		method string
		path   string
	}{
		{http.MethodGet, "/api/vehicles"},
		{http.MethodGet, "/api/services"},
		{http.MethodGet, "/api/requests"},
		{http.MethodGet, "/api/technicians"},
		{http.MethodGet, "/api/technicians/nearby?latitude=4.7&longitude=-74.0"},
		{http.MethodPost, "/api/payments"},
		{http.MethodGet, "/api/payments/1"},
		{http.MethodPost, "/api/ratings"},
		{http.MethodPost, "/api/fcm/update-token"},
		{http.MethodGet, "/api/users"},
		{http.MethodGet, "/api/rates"},
		{http.MethodGet, "/api/auth/me"},
		{http.MethodPut, "/api/auth/me"},
		{http.MethodGet, "/api/emergency-contacts"},
		{http.MethodPost, "/api/emergency-contacts"},
		{http.MethodGet, "/api/sos/active"},
		{http.MethodPost, "/api/sos"},
	}
	for _, c := range cases {
		rec := doJSON(t, h, c.method, c.path, nil, "")
		if rec.Code != http.StatusUnauthorized {
			t.Fatalf("%s %s esperaba 401, got %d: %s", c.method, c.path, rec.Code, rec.Body.String())
		}
		if got := extractJSONError(t, rec.Body.Bytes()); got != "Unauthenticated." {
			t.Fatalf("%s %s mensaje: %q", c.method, c.path, got)
		}
	}
}

// Paridad con test_user_can_show_service / test_user_can_show_technician.
func TestServiceAndTechnicianShow(t *testing.T) {
	db, h := newRouter(t)
	_, token := seedUser(t, db, "Show User", "show.user@example.com", models.RoleClient)
	svc := seedService(t, db, "Diagnóstico rápido", 40000)

	rec := doJSON(t, h, http.MethodGet, pathService(svc.ID), nil, token)
	if rec.Code != http.StatusOK {
		t.Fatalf("show service esperaba 200, got %d: %s", rec.Code, rec.Body.String())
	}
	var service struct {
		ID   int64  `json:"id"`
		Name string `json:"name"`
		Base string `json:"base_price"`
	}
	mustUnmarshal(t, rec.Body.Bytes(), &service)
	if service.ID != svc.ID || service.Name != "Diagnóstico rápido" || service.Base != "40000.00" {
		t.Fatalf("show service: %+v", service)
	}

	techUser, _ := seedUser(t, db, "Técnico Show", "tech.show@example.com", models.RoleTechnician)
	tech := models.Technician{UserID: techUser.ID, Availability: true, Specialty: ptrStr("Mecánica general")}
	if err := db.Create(&tech).Error; err != nil {
		t.Fatalf("seed technician: %v", err)
	}

	rec = doJSON(t, h, http.MethodGet, pathTechnician(tech.ID), nil, token)
	if rec.Code != http.StatusOK {
		t.Fatalf("show technician esperaba 200, got %d: %s", rec.Code, rec.Body.String())
	}
	var techBody struct {
		ID        int64  `json:"id"`
		Specialty string `json:"specialty"`
		User      any    `json:"user"`
		Rating    string `json:"rating"`
	}
	mustUnmarshal(t, rec.Body.Bytes(), &techBody)
	if techBody.ID != tech.ID || techBody.Specialty != "Mecánica general" || techBody.User == nil {
		t.Fatalf("show technician: %+v", techBody)
	}

	// 404 de recurso inexistente (route-model binding de Laravel).
	rec = doJSON(t, h, http.MethodGet, pathService(999999), nil, token)
	if rec.Code != http.StatusNotFound {
		t.Fatalf("show service inexistente esperaba 404, got %d", rec.Code)
	}
	rec = doJSON(t, h, http.MethodGet, pathTechnician(999999), nil, token)
	if rec.Code != http.StatusNotFound {
		t.Fatalf("show technician inexistente esperaba 404, got %d", rec.Code)
	}
}

// Paridad con test_client_cannot_update_service / test_client_cannot_delete_service.
func TestClientCannotMutateServices(t *testing.T) {
	db, h := newRouter(t)
	_, clientToken := seedUser(t, db, "Svc Client 2", "svc.client2@example.com", models.RoleClient)
	svc := seedService(t, db, "Solo Admin", 10000)

	rec := doJSON(t, h, http.MethodPut, pathService(svc.ID), map[string]any{
		"name": "Hackeado", "base_price": 1,
	}, clientToken)
	if rec.Code != http.StatusForbidden {
		t.Fatalf("update service cliente esperaba 403, got %d: %s", rec.Code, rec.Body.String())
	}

	rec = doJSON(t, h, http.MethodDelete, pathService(svc.ID), nil, clientToken)
	if rec.Code != http.StatusForbidden {
		t.Fatalf("delete service cliente esperaba 403, got %d", rec.Code)
	}

	// El recurso sigue intacto.
	var after models.Service
	db.First(&after, svc.ID)
	if after.Name != "Solo Admin" {
		t.Fatalf("el cliente modificó el servicio: %q", after.Name)
	}
}

func pathService(id int64) string {
	return "/api/services/" + int64ToString(id)
}

func pathTechnician(id int64) string {
	return "/api/technicians/" + int64ToString(id)
}
