package handlers_test

import (
	"fmt"
	"net/http"
	"testing"

	"github.com/roadassist/backend/internal/models"
)

// ---------- F6: perfil editable (PUT /api/auth/me) ----------

func TestUpdateMeProfileAndPassword(t *testing.T) {
	db, h := newRouter(t)
	user, token := seedUser(t, db, "Carlos Cliente", "carlos.f6@example.com", models.RoleClient)

	// Actualizar nombre y teléfono.
	rec := doJSON(t, h, http.MethodPut, "/api/auth/me", map[string]any{
		"name":  "Carlos Sánchez",
		"phone": "+57 300 412 8890",
	}, token)
	if rec.Code != http.StatusOK {
		t.Fatalf("PUT /auth/me esperaba 200, got %d: %s", rec.Code, rec.Body.String())
	}
	var out struct {
		Message string `json:"message"`
		User    struct {
			Name  string  `json:"name"`
			Phone *string `json:"phone"`
			Email string  `json:"email"`
		} `json:"user"`
	}
	mustUnmarshal(t, rec.Body.Bytes(), &out)
	if out.Message != "Profile updated successfully" {
		t.Fatalf("message inesperado: %q", out.Message)
	}
	if out.User.Name != "Carlos Sánchez" || out.User.Phone == nil || *out.User.Phone != "+57 300 412 8890" {
		t.Fatalf("usuario no actualizado: %+v", out.User)
	}
	if out.User.Email != user.Email {
		t.Fatalf("el email no debe cambiar: %q", out.User.Email)
	}

	// GET /auth/me refleja los cambios.
	rec = doJSON(t, h, http.MethodGet, "/api/auth/me", nil, token)
	if rec.Code != http.StatusOK {
		t.Fatalf("GET /auth/me esperaba 200, got %d", rec.Code)
	}
	mustUnmarshal(t, rec.Body.Bytes(), &out)
	if out.User.Name != "Carlos Sánchez" {
		t.Fatalf("me no refleja el nombre: %+v", out.User)
	}

	// Nombre vacío → 422.
	rec = doJSON(t, h, http.MethodPut, "/api/auth/me", map[string]any{"name": "  "}, token)
	if rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("nombre vacío esperaba 422, got %d: %s", rec.Code, rec.Body.String())
	}

	// Contraseña: current_password incorrecta → 422; correcta → 200.
	rec = doJSON(t, h, http.MethodPut, "/api/auth/me", map[string]any{
		"password": "nuevaClave1", "current_password": "incorrecta",
	}, token)
	if rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("current_password inválida esperaba 422, got %d: %s", rec.Code, rec.Body.String())
	}
	rec = doJSON(t, h, http.MethodPut, "/api/auth/me", map[string]any{
		"password": "nuevaClave1", "current_password": "password",
	}, token)
	if rec.Code != http.StatusOK {
		t.Fatalf("cambio de contraseña esperaba 200, got %d: %s", rec.Code, rec.Body.String())
	}

	// La contraseña nueva sirve para login y la vieja ya no.
	rec = doJSON(t, h, http.MethodPost, "/api/auth/login", map[string]any{
		"email": user.Email, "password": "password",
	}, "")
	if rec.Code != http.StatusUnauthorized {
		t.Fatalf("login con contraseña vieja esperaba 401, got %d", rec.Code)
	}
	rec = doJSON(t, h, http.MethodPost, "/api/auth/login", map[string]any{
		"email": user.Email, "password": "nuevaClave1",
	}, "")
	if rec.Code != http.StatusOK {
		t.Fatalf("login con contraseña nueva esperaba 200, got %d: %s", rec.Code, rec.Body.String())
	}

	// Sin token → 401.
	rec = doJSON(t, h, http.MethodPut, "/api/auth/me", map[string]any{"name": "X"}, "")
	if rec.Code != http.StatusUnauthorized {
		t.Fatalf("PUT /auth/me sin token esperaba 401, got %d", rec.Code)
	}
}

func TestUpdateMePrimaryVehicleOwnership(t *testing.T) {
	db, h := newRouter(t)
	carlos, token := seedUser(t, db, "Carlos Moto", "carlos.prim@example.com", models.RoleClient)
	other, _ := seedUser(t, db, "Otro Dueño", "otro.prim@example.com", models.RoleClient)

	own := models.Vehicle{UserID: carlos.ID, Brand: "Honda", Model: "XR 150", Year: 2026,
		Plate: "F6-001", FuelType: "gasoline", VehicleType: "motorcycle"}
	if err := db.Create(&own).Error; err != nil {
		t.Fatalf("seed own vehicle: %v", err)
	}
	foreign := models.Vehicle{UserID: other.ID, Brand: "Yamaha", Model: "MT-03", Year: 2024,
		Plate: "F6-002", FuelType: "gasoline", VehicleType: "motorcycle"}
	if err := db.Create(&foreign).Error; err != nil {
		t.Fatalf("seed foreign vehicle: %v", err)
	}

	// Vehículo propio → 200 y queda guardado.
	rec := doJSON(t, h, http.MethodPut, "/api/auth/me", map[string]any{
		"primary_vehicle_id": own.ID,
	}, token)
	if rec.Code != http.StatusOK {
		t.Fatalf("primary vehicle propio esperaba 200, got %d: %s", rec.Code, rec.Body.String())
	}
	var out struct {
		User struct {
			PrimaryVehicleID *int64 `json:"primary_vehicle_id"`
		} `json:"user"`
	}
	mustUnmarshal(t, rec.Body.Bytes(), &out)
	if out.User.PrimaryVehicleID == nil || *out.User.PrimaryVehicleID != own.ID {
		t.Fatalf("primary_vehicle_id no guardado: %+v", out.User)
	}

	// Vehículo ajeno → 422 y no se modifica.
	rec = doJSON(t, h, http.MethodPut, "/api/auth/me", map[string]any{
		"primary_vehicle_id": foreign.ID,
	}, token)
	if rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("primary vehicle ajeno esperaba 422, got %d: %s", rec.Code, rec.Body.String())
	}
	var fresh models.User
	db.First(&fresh, carlos.ID)
	if fresh.PrimaryVehicleID == nil || *fresh.PrimaryVehicleID != own.ID {
		t.Fatalf("el principal cambió con un vehículo ajeno: %+v", fresh.PrimaryVehicleID)
	}

	// 0 → limpia el principal.
	rec = doJSON(t, h, http.MethodPut, "/api/auth/me", map[string]any{
		"primary_vehicle_id": 0,
	}, token)
	if rec.Code != http.StatusOK {
		t.Fatalf("limpiar primary vehicle esperaba 200, got %d", rec.Code)
	}
	db.First(&fresh, carlos.ID)
	if fresh.PrimaryVehicleID != nil {
		t.Fatalf("primary_vehicle_id debería ser nil, got %v", *fresh.PrimaryVehicleID)
	}
}

// ---------- F6: cilindraje y tipo de llanta ----------

func TestVehicleEngineCCAndTireType(t *testing.T) {
	db, h := newRouter(t)
	_, token := seedUser(t, db, "Moto F6", "moto.f6@example.com", models.RoleClient)

	// Crear con cc + llanta.
	rec := doJSON(t, h, http.MethodPost, "/api/vehicles", map[string]any{
		"brand": "Honda", "model": "XR 150", "year": 2026, "plate": "CC-001",
		"fuel_type": "gasoline", "vehicle_type": "motorcycle",
		"engine_cc": 149, "tire_type": "sellomatic",
	}, token)
	if rec.Code != http.StatusCreated {
		t.Fatalf("crear vehículo con cc esperaba 201, got %d: %s", rec.Code, rec.Body.String())
	}
	var created struct {
		Vehicle struct {
			ID        int64   `json:"id"`
			EngineCC  *int    `json:"engine_cc"`
			TireType  *string `json:"tire_type"`
			VehicleTy string  `json:"vehicle_type"`
		} `json:"vehicle"`
	}
	mustUnmarshal(t, rec.Body.Bytes(), &created)
	if created.Vehicle.EngineCC == nil || *created.Vehicle.EngineCC != 149 {
		t.Fatalf("engine_cc no guardado: %+v", created.Vehicle)
	}
	if created.Vehicle.TireType == nil || *created.Vehicle.TireType != "sellomatic" {
		t.Fatalf("tire_type no guardado: %+v", created.Vehicle)
	}
	vid := created.Vehicle.ID

	// Sin los campos nuevos (payload previo) sigue funcionando.
	rec = doJSON(t, h, http.MethodPost, "/api/vehicles", map[string]any{
		"brand": "Toyota", "model": "Corolla", "year": 2020, "plate": "CC-002",
		"fuel_type": "gasoline", "vehicle_type": "car",
	}, token)
	if rec.Code != http.StatusCreated {
		t.Fatalf("payload previo esperaba 201, got %d: %s", rec.Code, rec.Body.String())
	}
	var plain struct {
		Vehicle struct {
			EngineCC *int    `json:"engine_cc"`
			TireType *string `json:"tire_type"`
		} `json:"vehicle"`
	}
	mustUnmarshal(t, rec.Body.Bytes(), &plain)
	if plain.Vehicle.EngineCC != nil || plain.Vehicle.TireType != nil {
		t.Fatalf("vehículo sin datos nuevos debería tener null: %+v", plain.Vehicle)
	}

	// Valores inválidos → 422.
	rec = doJSON(t, h, http.MethodPost, "/api/vehicles", map[string]any{
		"brand": "Mala", "model": "Moto", "year": 2024, "plate": "CC-003",
		"fuel_type": "gasoline", "vehicle_type": "motorcycle",
		"engine_cc": 10,
	}, token)
	if rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("engine_cc fuera de rango esperaba 422, got %d: %s", rec.Code, rec.Body.String())
	}
	rec = doJSON(t, h, http.MethodPost, "/api/vehicles", map[string]any{
		"brand": "Mala", "model": "Moto", "year": 2024, "plate": "CC-004",
		"fuel_type": "gasoline", "vehicle_type": "motorcycle",
		"tire_type": "inventada",
	}, token)
	if rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("tire_type inválido esperaba 422, got %d: %s", rec.Code, rec.Body.String())
	}

	// Actualizar cc/llanta y luego limpiar cc con 0.
	rec = doJSON(t, h, http.MethodPut, fmt.Sprintf("/api/vehicles/%d", vid), map[string]any{
		"engine_cc": 321, "tire_type": "neumatico",
	}, token)
	if rec.Code != http.StatusOK {
		t.Fatalf("update cc esperaba 200, got %d: %s", rec.Code, rec.Body.String())
	}
	mustUnmarshal(t, rec.Body.Bytes(), &created)
	if created.Vehicle.EngineCC == nil || *created.Vehicle.EngineCC != 321 ||
		created.Vehicle.TireType == nil || *created.Vehicle.TireType != "neumatico" {
		t.Fatalf("update cc/llanta: %+v", created.Vehicle)
	}
	rec = doJSON(t, h, http.MethodPut, fmt.Sprintf("/api/vehicles/%d", vid), map[string]any{
		"engine_cc": 0,
	}, token)
	if rec.Code != http.StatusOK {
		t.Fatalf("limpiar cc esperaba 200, got %d: %s", rec.Code, rec.Body.String())
	}
	mustUnmarshal(t, rec.Body.Bytes(), &created)
	if created.Vehicle.EngineCC != nil {
		t.Fatalf("engine_cc debería ser nil tras 0: %+v", created.Vehicle.EngineCC)
	}
}

// ---------- F6: contactos de emergencia ----------

func TestEmergencyContactsCRUDAndOwnership(t *testing.T) {
	db, h := newRouter(t)
	_, token := seedUser(t, db, "Contactos F6", "contactos.f6@example.com", models.RoleClient)
	_, otherToken := seedUser(t, db, "Otro F6", "otro.contactos@example.com", models.RoleClient)

	// Crear.
	rec := doJSON(t, h, http.MethodPost, "/api/emergency-contacts", map[string]any{
		"name": "Laura Sánchez", "phone": "+57 311 890 2234", "relationship": "Hermana",
	}, token)
	if rec.Code != http.StatusCreated {
		t.Fatalf("crear contacto esperaba 201, got %d: %s", rec.Code, rec.Body.String())
	}
	var created struct {
		Message string `json:"message"`
		Contact struct {
			ID           int64   `json:"id"`
			Name         string  `json:"name"`
			Phone        string  `json:"phone"`
			Relationship *string `json:"relationship"`
		} `json:"contact"`
	}
	mustUnmarshal(t, rec.Body.Bytes(), &created)
	if created.Contact.ID == 0 || created.Contact.Name != "Laura Sánchez" {
		t.Fatalf("contacto creado: %+v", created)
	}
	cid := created.Contact.ID

	// Validación.
	rec = doJSON(t, h, http.MethodPost, "/api/emergency-contacts", map[string]any{
		"name": "", "phone": "123",
	}, token)
	if rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("contacto inválido esperaba 422, got %d", rec.Code)
	}

	// Listar.
	rec = doJSON(t, h, http.MethodGet, "/api/emergency-contacts", nil, token)
	if rec.Code != http.StatusOK {
		t.Fatalf("listar contactos esperaba 200, got %d", rec.Code)
	}
	list := listData(t, rec.Body.Bytes())
	if len(list) != 1 {
		t.Fatalf("esperaba 1 contacto, got %d", len(list))
	}

	// Otro usuario no puede editar ni borrar.
	rec = doJSON(t, h, http.MethodPut, fmt.Sprintf("/api/emergency-contacts/%d", cid), map[string]any{
		"name": "Hackeado", "phone": "3000000000",
	}, otherToken)
	if rec.Code != http.StatusForbidden {
		t.Fatalf("update ajeno esperaba 403, got %d: %s", rec.Code, rec.Body.String())
	}
	rec = doJSON(t, h, http.MethodDelete, fmt.Sprintf("/api/emergency-contacts/%d", cid), nil, otherToken)
	if rec.Code != http.StatusForbidden {
		t.Fatalf("delete ajeno esperaba 403, got %d", rec.Code)
	}

	// Editar propio.
	rec = doJSON(t, h, http.MethodPut, fmt.Sprintf("/api/emergency-contacts/%d", cid), map[string]any{
		"name": "Laura S.", "phone": "+57 311 890 2234", "relationship": "Hermana",
	}, token)
	if rec.Code != http.StatusOK {
		t.Fatalf("update propio esperaba 200, got %d: %s", rec.Code, rec.Body.String())
	}

	// Límite de 5.
	for i := 0; i < 4; i++ {
		rec = doJSON(t, h, http.MethodPost, "/api/emergency-contacts", map[string]any{
			"name": fmt.Sprintf("Contacto %d", i), "phone": "3000000000",
		}, token)
		if rec.Code != http.StatusCreated {
			t.Fatalf("contacto %d esperaba 201, got %d: %s", i, rec.Code, rec.Body.String())
		}
	}
	rec = doJSON(t, h, http.MethodPost, "/api/emergency-contacts", map[string]any{
		"name": "Sexto", "phone": "3000000000",
	}, token)
	if rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("sexto contacto esperaba 422, got %d: %s", rec.Code, rec.Body.String())
	}

	// Borrar propio.
	rec = doJSON(t, h, http.MethodDelete, fmt.Sprintf("/api/emergency-contacts/%d", cid), nil, token)
	if rec.Code != http.StatusOK {
		t.Fatalf("delete propio esperaba 200, got %d", rec.Code)
	}
	rec = doJSON(t, h, http.MethodGet, "/api/emergency-contacts", nil, token)
	list = listData(t, rec.Body.Bytes())
	if len(list) != 4 {
		t.Fatalf("esperaba 4 contactos tras borrar, got %d", len(list))
	}

	// Sin token → 401.
	if rec := doJSON(t, h, http.MethodGet, "/api/emergency-contacts", nil, ""); rec.Code != http.StatusUnauthorized {
		t.Fatalf("contactos sin token esperaba 401, got %d", rec.Code)
	}
}

// ---------- F6: Moto SOS ----------

func TestSOSFlow(t *testing.T) {
	db, h := newRouter(t)
	user, token := seedUser(t, db, "SOS F6", "sos.f6@example.com", models.RoleClient)
	_, otherToken := seedUser(t, db, "Otro SOS", "otro.sos@example.com", models.RoleClient)

	// Un contacto de emergencia para verificar que se devuelve con la alerta.
	rec := doJSON(t, h, http.MethodPost, "/api/emergency-contacts", map[string]any{
		"name": "Laura Sánchez", "phone": "+57 311 890 2234",
	}, token)
	if rec.Code != http.StatusCreated {
		t.Fatalf("contacto previo: %d", rec.Code)
	}

	// Sin coordenadas → 422.
	rec = doJSON(t, h, http.MethodPost, "/api/sos", map[string]any{}, token)
	if rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("SOS sin coordenadas esperaba 422, got %d: %s", rec.Code, rec.Body.String())
	}

	// Activar SOS.
	rec = doJSON(t, h, http.MethodPost, "/api/sos", map[string]any{
		"latitude": 4.7110, "longitude": -74.0721, "message": "Pinchazo en la Av. Las Palmas",
	}, token)
	if rec.Code != http.StatusCreated {
		t.Fatalf("crear SOS esperaba 201, got %d: %s", rec.Code, rec.Body.String())
	}
	var created struct {
		Message string `json:"message"`
		Alert   struct {
			ID       int64   `json:"id"`
			Status   string  `json:"status"`
			Latitude float64 `json:"latitude"`
		} `json:"alert"`
		Contacts []map[string]any `json:"contacts"`
	}
	mustUnmarshal(t, rec.Body.Bytes(), &created)
	if created.Alert.ID == 0 || created.Alert.Status != "active" {
		t.Fatalf("alerta creada: %+v", created)
	}
	if len(created.Contacts) != 1 {
		t.Fatalf("esperaba 1 contacto en la respuesta, got %d", len(created.Contacts))
	}
	firstID := created.Alert.ID

	// GET active.
	rec = doJSON(t, h, http.MethodGet, "/api/sos/active", nil, token)
	if rec.Code != http.StatusOK {
		t.Fatalf("active esperaba 200, got %d", rec.Code)
	}
	var active struct {
		Alert *struct {
			ID     int64  `json:"id"`
			Status string `json:"status"`
		} `json:"alert"`
	}
	mustUnmarshal(t, rec.Body.Bytes(), &active)
	if active.Alert == nil || active.Alert.ID != firstID {
		t.Fatalf("active no devuelve la alerta: %+v", active)
	}

	// Una segunda activación resuelve la primera: solo una activa por usuario.
	rec = doJSON(t, h, http.MethodPost, "/api/sos", map[string]any{
		"latitude": 4.7000, "longitude": -74.0800,
	}, token)
	if rec.Code != http.StatusCreated {
		t.Fatalf("segundo SOS esperaba 201, got %d", rec.Code)
	}
	rec = doJSON(t, h, http.MethodGet, "/api/sos/active", nil, token)
	mustUnmarshal(t, rec.Body.Bytes(), &active)
	if active.Alert == nil || active.Alert.ID == firstID {
		t.Fatalf("la segunda alerta debe ser la activa: %+v", active)
	}
	secondID := active.Alert.ID

	var first models.SOSAlert
	db.First(&first, firstID)
	if first.Status != models.SOSStatusResolved || first.ResolvedAt == nil {
		t.Fatalf("la primera alerta debió resolverse: %+v", first)
	}

	// Otro usuario no puede resolverla.
	rec = doJSON(t, h, http.MethodPost, fmt.Sprintf("/api/sos/%d/resolve", secondID), nil, otherToken)
	if rec.Code != http.StatusForbidden {
		t.Fatalf("resolve ajeno esperaba 403, got %d: %s", rec.Code, rec.Body.String())
	}

	// El dueño la finaliza.
	rec = doJSON(t, h, http.MethodPost, fmt.Sprintf("/api/sos/%d/resolve", secondID), nil, token)
	if rec.Code != http.StatusOK {
		t.Fatalf("resolve propio esperaba 200, got %d: %s", rec.Code, rec.Body.String())
	}
	var resolved struct {
		Alert struct {
			Status     string  `json:"status"`
			ResolvedAt *string `json:"resolved_at"`
		} `json:"alert"`
	}
	mustUnmarshal(t, rec.Body.Bytes(), &resolved)
	if resolved.Alert.Status != "resolved" || resolved.Alert.ResolvedAt == nil {
		t.Fatalf("alerta no resuelta: %+v", resolved)
	}

	// Sin alerta activa → alert null.
	rec = doJSON(t, h, http.MethodGet, "/api/sos/active", nil, token)
	mustUnmarshal(t, rec.Body.Bytes(), &active)
	if active.Alert != nil {
		t.Fatalf("no debería quedar alerta activa: %+v", active.Alert)
	}

	// 404 para id inexistente.
	rec = doJSON(t, h, http.MethodPost, "/api/sos/999999/resolve", nil, token)
	if rec.Code != http.StatusNotFound {
		t.Fatalf("resolve inexistente esperaba 404, got %d", rec.Code)
	}

	// Sin token → 401.
	if rec := doJSON(t, h, http.MethodGet, "/api/sos/active", nil, ""); rec.Code != http.StatusUnauthorized {
		t.Fatalf("active sin token esperaba 401, got %d", rec.Code)
	}
	if rec := doJSON(t, h, http.MethodPost, "/api/sos", map[string]any{"latitude": 4.7, "longitude": -74.0}, ""); rec.Code != http.StatusUnauthorized {
		t.Fatalf("crear SOS sin token esperaba 401, got %d", rec.Code)
	}
	_ = user
}
