package handlers_test

import (
	"encoding/json"
	"net/http"
	"strings"
	"testing"

	"gorm.io/gorm"

	"github.com/roadassist/backend/internal/auth"
	"github.com/roadassist/backend/internal/models"
)

// ---------- Helpers de fixture ----------

func seedUser(t *testing.T, db *gorm.DB, name, email, role string) (*models.User, string) {
	t.Helper()
	hash, err := auth.Hash("password", 4)
	if err != nil {
		t.Fatalf("hasheando seed password: %v", err)
	}
	u := models.User{Name: name, Email: email, Password: hash, Role: role}
	if err := db.Create(&u).Error; err != nil {
		t.Fatalf("seed user: %v", err)
	}
	token, _, err := testJwtManager().Issue(u.ID, u.Role)
	if err != nil {
		t.Fatalf("issue token: %v", err)
	}
	return &u, token
}

func seedService(t *testing.T, db *gorm.DB, name string, base float64) *models.Service {
	t.Helper()
	s := models.Service{Name: name, BasePrice: base, DurationMinutes: 30, IsActive: true}
	if err := db.Create(&s).Error; err != nil {
		t.Fatalf("seed service: %v", err)
	}
	return &s
}

type rateJSON struct {
	Data struct {
		ID        int64 `json:"id"`
		ServiceID int64 `json:"service_id"`
		Service   *struct {
			ID   int64  `json:"id"`
			Name string `json:"name"`
		} `json:"service"`
		BasePrice         float64 `json:"base_price"`
		PerKmPrice        float64 `json:"per_km_price"`
		PerHourPrice      float64 `json:"per_hour_price"`
		NightSurchargePct float64 `json:"night_surcharge_pct"`
		TotalPrice        float64 `json:"total_price"`
	} `json:"data"`
	Message string `json:"message"`
}

// ---------- Vehicles ----------

func TestVehicleFullFlow(t *testing.T) {
	db, h := newRouter(t)
	_, token := seedUser(t, db, "Veh Owner", "veh.owner2@example.com", models.RoleClient)

	vehicleBody := map[string]any{
		"brand": "Renault", "model": "Logan",
		"year": 2020, "plate": "ABC-123",
		"fuel_type": "gasoline", "vehicle_type": "car",
	}

	// Create
	rec := doJSON(t, h, http.MethodPost, "/api/vehicles", vehicleBody, token)
	if rec.Code != http.StatusCreated {
		t.Fatalf("create esperaba 201, got %d: %s", rec.Code, rec.Body.String())
	}
	var created struct {
		Message string         `json:"message"`
		Vehicle map[string]any `json:"vehicle"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &created); err != nil {
		t.Fatalf("cuerpo create inválido: %v", err)
	}
	if created.Message != "Vehicle created successfully" {
		t.Fatalf("mensaje create inesperado: %q", created.Message)
	}
	vehID, _ := created.Vehicle["id"].(float64)
	if int64(vehID) == 0 {
		t.Fatalf("vehicle.id ausente: %v", created.Vehicle)
	}
	// Paridad VehicleResource: SIN user_id y SIN updated_at
	if _, has := created.Vehicle["user_id"]; has {
		t.Fatalf("VehicleResource no debe exponer user_id: %v", created.Vehicle)
	}
	if _, has := created.Vehicle["updated_at"]; has {
		t.Fatalf("VehicleResource no debe exponer updated_at: %v", created.Vehicle)
	}

	// Index
	rec = doJSON(t, h, http.MethodGet, "/api/vehicles", nil, token)
	if rec.Code != http.StatusOK {
		t.Fatalf("index esperaba 200, got %d", rec.Code)
	}
	if !strings.Contains(rec.Body.String(), "ABC-123") {
		t.Fatalf("index sin el vehículo: %s", rec.Body.String())
	}

	// Update (parcial) — pad copy + random placa para no chocar el unique
	rec = doJSON(t, h, http.MethodPut, "/api/vehicles/1", map[string]any{
		"model": "Logan Life",
	}, token)
	if rec.Code != http.StatusOK {
		t.Fatalf("update esperaba 200, got %d: %s", rec.Code, rec.Body.String())
	}
	if !strings.Contains(rec.Body.String(), "Logan Life") {
		t.Fatalf("update no aplicado: %s", rec.Body.String())
	}

	// Show path con id inválido → 404 paridad Laravel
	rec = doJSON(t, h, http.MethodGet, "/api/vehicles/abc", nil, token)
	if rec.Code != http.StatusNotFound {
		t.Fatalf("show a-zA esperaba 404, got %d", rec.Code)
	}

	// Delete
	rec = doJSON(t, h, http.MethodDelete, "/api/vehicles/1", nil, token)
	if rec.Code != http.StatusOK {
		t.Fatalf("delete esperaba 200, got %d: %s", rec.Code, rec.Body.String())
	}
	if !strings.Contains(rec.Body.String(), "deleted successfully") {
		t.Fatalf("delete body inesperado: %s", rec.Body.String())
	}

	// Delete de nuevo → 404 paridad Route Binding
	rec = doJSON(t, h, http.MethodDelete, "/api/vehicles/1", nil, token)
	if rec.Code != http.StatusNotFound {
		t.Fatalf("delete de vehicle inexistente esperaba 404, got %d", rec.Code)
	}
}

func TestVehicleOwnershipForbidden(t *testing.T) {
	db, h := newRouter(t)

	ownUser, _ := seedUser(t, db, "Owner A", "owner.a@example.com", models.RoleClient)
	_, otherToken := seedUser(t, db, "Owner B", "owner.b@example.com", models.RoleClient)

	v := models.Vehicle{UserID: ownUser.ID, Brand: "Toyota", Model: "Hilux", Year: 2021,
		Plate: "XYZ-001", FuelType: "gasoline", VehicleType: "car"}
	if err := db.Create(&v).Error; err != nil {
		t.Fatalf("seed vehicle: %v", err)
	}

	// El camio mutation de ajeno: 403 paridad Laravel ownership check.
	rec := doJSON(t, h, http.MethodPut, pathVehicle(v.ID), map[string]any{
		"model": "Asalto", "year": 2022, "plate": "XYZ-002",
	}, otherToken)
	if rec.Code != http.StatusForbidden {
		t.Fatalf("update ajeno esperaba 403, got %d: %s", rec.Code, rec.Body.String())
	}

	rec = doJSON(t, h, http.MethodDelete, pathVehicle(v.ID), nil, otherToken)
	if rec.Code != http.StatusForbidden {
		t.Fatalf("delete ajeno esperaba 403, got %d", rec.Code)
	}

	rec = doJSON(t, h, http.MethodGet, pathVehicle(v.ID), nil, otherToken)
	if rec.Code != http.StatusForbidden {
		t.Fatalf("show ajeno esperaba 403, got %d", rec.Code)
	}
}

func pathVehicle(id int64) string {
	return "/api/vehicles/" + int64ToString(id)
}

func int64ToString(v int64) string {
	var b [21]byte
	i := len(b)
	if v == 0 {
		return "0"
	}
	neg := v < 0
	if neg {
		v *= -1
	}
	for v > 0 {
		i--
		b[i] = byte('0' + v%10)
		v /= 10
	}
	if neg {
		i--
		b[i] = '-'
	}
	return string(b[i:])
}

func TestVehicleValidation(t *testing.T) {
	db, h := newRouter(t)
	_, token := seedUser(t, db, "Valid Man", "valid.man@example.com", models.RoleClient)

	yearTooLow := map[string]any{
		"brand": "X", "model": "Y", "year": 1899, "plate": "LOW-0001",
		"fuel_type": "gasoline", "vehicle_type": "car",
	}
	rec := doJSON(t, h, http.MethodPost, "/api/vehicles", yearTooLow, token)
	if rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("year 1899 esperaba 422, got %d: %s", rec.Code, rec.Body.String())
	}
	if !strings.Contains(rec.Body.String(), "year") {
		t.Fatalf("respuesta sin campo year: %s", rec.Body.String())
	}

	badFuel := map[string]any{
		"brand": "X", "model": "Y", "year": 2020, "plate": "FUEL-001",
		"fuel_type": "diesel", "vehicle_type": "car",
	}
	rec = doJSON(t, h, http.MethodPost, "/api/vehicles", badFuel, token)
	if rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("fuel diesel esperaba 422, got %d", rec.Code)
	}
	if !strings.Contains(rec.Body.String(), "fuel_type") {
		t.Fatalf("respuesta sin campo fuel_type: %s", rec.Body.String())
	}
}

func TestVehicleDuplicatePlate422(t *testing.T) {
	db, h := newRouter(t)
	_, token := seedUser(t, db, "Plate Man", "plate.man@example.com", models.RoleClient)

	first := map[string]any{
		"brand": "Mazda", "model": "3", "year": 2019, "plate": "DUP-010",
		"fuel_type": "gasoline", "vehicle_type": "car",
	}
	if rec := doJSON(t, h, http.MethodPost, "/api/vehicles", first, token); rec.Code != http.StatusCreated {
		t.Fatalf("primer create esperaba 201, got %d: %s", rec.Code, rec.Body.String())
	}
	second := map[string]any{
		"brand": "Mazda", "model": "3 Sport", "year": 2020, "plate": "DUP-010",
		"fuel_type": "gasoline", "vehicle_type": "car",
	}
	rec := doJSON(t, h, http.MethodPost, "/api/vehicles", second, token)
	if rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("placa duplicada esperaba 422, got %d: %s", rec.Code, rec.Body.String())
	}
}

// ---------- Services ----------

func TestServicesVisibilityGating(t *testing.T) {
	db, h := newRouter(t)
	_, clientToken := seedUser(t, db, "Svc Client", "svc.client@example.com", models.RoleClient)
	_, adminToken := seedUser(t, db, "Svc Admin", "svc.admin@example.com", models.RoleAdmin)

	if err := db.Create(&models.Service{Name: "Activo", BasePrice: 100, DurationMinutes: 30, IsActive: true}).Error; err != nil {
		t.Fatalf("seed activo: %v", err)
	}
	if err := db.Create(&models.Service{Name: "Inactivo", BasePrice: 200, DurationMinutes: 30, IsActive: false}).Error; err != nil {
		t.Fatalf("seed inactivo: %v", err)
	}

	// Cliente ve solo activas
	rec := doJSON(t, h, http.MethodGet, "/api/services", nil, clientToken)
	if rec.Code != http.StatusOK {
		t.Fatalf("index cliente esperaba 200, got %d", rec.Code)
	}
	body := rec.Body.String()
	if !strings.Contains(body, "Activo") {
		t.Fatalf("index cliente sin la activa: %s", body)
	}
	if strings.Contains(body, "Inactivo") {
		t.Fatalf("index cliente filtró la inactiva mal: %s", body)
	}

	// Admin ve todas
	rec = doJSON(t, h, http.MethodGet, "/api/services", nil, adminToken)
	body = rec.Body.String()
	if !strings.Contains(body, "Activo") || !strings.Contains(body, "Inactivo") {
		t.Fatalf("index admin debería ver ambas: %s", body)
	}

	// Cliente crea → 403
	rec = doJSON(t, h, http.MethodPost, "/api/services", map[string]any{
		"name": "Nuevo", "base_price": 150,
	}, clientToken)
	if rec.Code != http.StatusForbidden {
		t.Fatalf("create cliente esperaba 403, got %d", rec.Code)
	}

	// Admin crea → 201
	rec = doJSON(t, h, http.MethodPost, "/api/services", map[string]any{
		"name": "Nuevo", "base_price": 150,
	}, adminToken)
	if rec.Code != http.StatusCreated {
		t.Fatalf("create admin esperaba 201, got %d: %s", rec.Code, rec.Body.String())
	}
}

// ---------- Rates ----------

func TestRatesAdminOnlyAndCalculate(t *testing.T) {
	db, h := newRouter(t)
	_, adminToken := seedUser(t, db, "Rate Admin", "rate.admin@example.com", models.RoleAdmin)
	_, clientToken := seedUser(t, db, "Rate Client", "rate.client@example.com", models.RoleClient)

	svc := seedService(t, db, "Diagnóstico rápido", 40000)

	// Cliente no puede listar
	rec := doJSON(t, h, http.MethodGet, "/api/rates", nil, clientToken)
	if rec.Code != http.StatusForbidden {
		t.Fatalf("rates cliente esperaba 403, got %d", rec.Code)
	}

	// Admin crea rate (per_km 500, per_hour 10000, noct 25%, weekend 15%)
	body := map[string]any{
		"service_id":            svc.ID,
		"base_price":            40000,
		"per_km_price":          500,
		"per_hour_price":        10000,
		"night_surcharge_pct":   25.0,
		"weekend_surcharge_pct": 15.0,
	}
	rec = doJSON(t, h, http.MethodPost, "/api/rates", body, adminToken)
	if rec.Code != http.StatusCreated {
		t.Fatalf("rate create esperaba 201, got %d: %s", rec.Code, rec.Body.String())
	}
	var created rateJSON
	if err := json.Unmarshal(rec.Body.Bytes(), &created); err != nil {
		t.Fatalf("cuerpo rate create inválido: %v", err)
	}
	if created.Data.Service == nil || created.Data.Service.Name != "Diagnóstico rápido" {
		t.Fatalf("rate sin service embebido: %+v", created.Data)
	}
	if created.Data.NightSurchargePct != 25 {
		t.Fatalf("recargo nocturno esperaba 25: %v", created.Data.NightSurchargePct)
	}

	rateID := created.Data.ID

	// Cálculo simple (sin recargos): base + per_km*10 + per_hour*0.5
	// 40000 + 500*10 + 10000*0.5 = 40000 + 5000 + 5000 = 50000
	rec = doJSON(t, h, http.MethodPost, "/api/rates/calculate", map[string]any{
		"rate_id": rateID, "distance_km": 10, "estimated_hours": 0.5,
	}, adminToken)
	if rec.Code != http.StatusOK {
		t.Fatalf("calculate esperaba 200, got %d: %s", rec.Code, rec.Body.String())
	}
	var calc struct {
		Data struct {
			TotalPrice float64 `json:"total_price"`
		} `json:"data"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &calc); err != nil {
		t.Fatalf("cuerpo calculate inválido: %v", err)
	}
	if calc.Data.TotalPrice != 50000 {
		t.Fatalf("total simple esperaba 50000, got %v", calc.Data.TotalPrice)
	}

	// Paridad del RateCalculator PHP: ambos recargos se aplican sobre el
	// SUBTOTAL (no secuencial): 50000*0.25 + 50000*0.15 = 20000 → 70000.
	rec = doJSON(t, h, http.MethodPost, "/api/rates/calculate", map[string]any{
		"rate_id": rateID, "distance_km": 10, "estimated_hours": 0.5,
		"is_night": true, "is_weekend": true,
	}, adminToken)
	if rec.Code != http.StatusOK {
		t.Fatalf("calculate nocturno esperaba 200, got %d", rec.Code)
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &calc); err != nil {
		t.Fatalf("cuerpo calculate nocturno inválido: %v", err)
	}
	if calc.Data.TotalPrice != 70000 {
		t.Fatalf("total recargado esperaba 70000, got %v", calc.Data.TotalPrice)
	}
}

func TestRateUpdateMissingBasePrice422(t *testing.T) {
	db, h := newRouter(t)
	_, adminToken := seedUser(t, db, "Rate Upd", "rate.upd@example.com", models.RoleAdmin)
	svc := seedService(t, db, "Grúa", 150000)

	body := map[string]any{"service_id": svc.ID, "base_price": 150000}
	rec := doJSON(t, h, http.MethodPost, "/api/rates", body, adminToken)
	if rec.Code != http.StatusCreated {
		t.Fatalf("create rate esperaba 201, got %d: %s", rec.Code, rec.Body.String())
	}
	var created rateJSON
	_ = json.Unmarshal(rec.Body.Bytes(), &created)
	rateID := created.Data.ID

	// Update SIN base_price: 422 paridad Laravel reutiliza StoreRateRequest.
	rec = doJSON(t, h, http.MethodPut, "/api/rates/"+int64ToString(rateID), map[string]any{
		"per_km_price": 3500,
	}, adminToken)
	if rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("update sin base_price esperaba 422, got %d: %s", rec.Code, rec.Body.String())
	}
}
