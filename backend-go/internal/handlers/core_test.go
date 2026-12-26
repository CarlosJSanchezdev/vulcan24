package handlers_test

import (
	"encoding/json"
	"fmt"
	"net/http"
	"testing"

	"gorm.io/gorm"

	"github.com/roadassist/backend/internal/models"
)

// ---------- Service Requests ----------

// Flujo feliz completo: cliente crea → técnico acepta → avanza estados →
// finished libera al técnico (paridad releaseTechnician).
func TestServiceRequestFullFlow(t *testing.T) {
	db, h := newRouter(t)

	client, cToken := seedUser(t, db, "Cliente Req", "client.req@example.com", models.RoleClient)
	techUser, tToken := seedUser(t, db, "Técnico Req", "tech.req@example.com", models.RoleTechnician)
	svc := seedService(t, db, "Reparación de pinchazos", 60000)

	// seedVehicle directo en DB
	veh := models.Vehicle{UserID: client.ID, Brand: "Toyota", Model: "Corolla", Year: 2020,
		Plate: "REQ-001", FuelType: "gasoline", VehicleType: "car"}
	if err := db.Create(&veh).Error; err != nil {
		t.Fatalf("seed vehicle: %v", err)
	}
	// El usuario técnico nace con technician (seedUser no lo crea: crearlo)
	tech := models.Technician{UserID: techUser.ID, Availability: true,
		Specialty: ptrStr("Mecánica general")}
	if err := db.Create(&tech).Error; err != nil {
		t.Fatalf("seed technician: %v", err)
	}

	// --- store (cliente) --- sin auto-asignación (Sprint 8)
	rec := doJSON(t, h, http.MethodPost, "/api/requests", map[string]any{
		"vehicle_id": veh.ID, "service_id": svc.ID,
		"latitude": 9.142789, "longitude": -79.725510,
	}, cToken)
	if rec.Code != http.StatusCreated {
		t.Fatalf("store esperaba 201, got %d: %s", rec.Code, rec.Body.String())
	}
	var created struct {
		Message string `json:"message"`
		Request struct {
			ID           int64  `json:"id"`
			UserID       int64  `json:"user_id"`
			Status       string `json:"status"`
			TechnicianID *int64 `json:"technician_id"`
			Vehicle      any    `json:"vehicle"`
			Service      any    `json:"service"`
		} `json:"request"`
	}
	mustUnmarshal(t, rec.Body.Bytes(), &created)
	if created.Message != "Service request created successfully" {
		t.Fatalf("message != 'Service request created successfully': %q", created.Message)
	}
	if created.Request.Status != "pending" || created.Request.TechnicianID != nil {
		t.Fatalf("store debe dejar pending/sin técnico: %+v", created.Request)
	}
	if created.Request.Vehicle == nil && created.Request.Service == nil {
		t.Fatalf("store debe incluir vehicle y service (load)")
	}

	reqPath := fmt.Sprintf("/api/requests/%d/accept", created.Request.ID)
	reqPathID := fmt.Sprintf("/api/requests/%d", created.Request.ID)

	// --- accept (otro técnico sin ser el dueño) — cliente no puede aceptar
	rec = doJSON(t, h, http.MethodPost, reqPath, nil, cToken)
	if rec.Code != http.StatusForbidden {
		t.Fatalf("accept como cliente esperaba 403, got %d", rec.Code)
	}
	if got := extractJSONError(t, rec.Body.Bytes()); got != "Only technicians can accept requests" {
		t.Fatalf("error 403 accept: %q", got)
	}

	// --- accept (técnico) ---
	rec = doJSON(t, h, http.MethodPost, reqPath, nil, tToken)
	if rec.Code != http.StatusOK {
		t.Fatalf("accept esperaba 200, got %d: %s", rec.Code, rec.Body.String())
	}
	var accepted struct {
		Message string `json:"message"`
		Request struct {
			Status       string `json:"status"`
			TechnicianID int64  `json:"technician_id"`
		} `json:"request"`
	}
	mustUnmarshal(t, rec.Body.Bytes(), &accepted)
	if accepted.Message != "Request accepted successfully" ||
		accepted.Request.Status != "assigned" {
		t.Fatalf("accept: %+v", accepted)
	}
	if accepted.Request.TechnicianID != tech.ID {
		t.Fatalf("technician_id != %d: %d", tech.ID, accepted.Request.TechnicianID)
	}
	// técnico bloqueado
	var techAfter models.Technician
	db.First(&techAfter, tech.ID)
	if techAfter.Availability {
		t.Fatalf("accept debe poner availability=false")
	}

	// --- doble accept → 422 (paridad 'Request is not available')
	rec = doJSON(t, h, http.MethodPost, reqPath, nil, tToken)
	if rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("do-accept esperaba 422, got %d: %s", rec.Code, rec.Body.String())
	}

	// --- técnico avanza con estados inválidos/ válidos
	rec = doJSON(t, h, http.MethodPut, reqPathID, map[string]any{
		"status": "pending", // técnico no permitido
	}, tToken)
	if rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("status pendiente técnico esperaba 422, got %d", rec.Code)
	}

	for _, st := range []string{"on_way", "on_site", "in_progress", "finished"} {
		rec = doJSON(t, h, http.MethodPut, reqPathID, map[string]any{"status": st}, tToken)
		if rec.Code != http.StatusOK {
			t.Fatalf("transición %s esperaba 200, got %d: %s", st, rec.Code, rec.Body.String())
		}
	}

	// --- finished libera técnico + finished_at
	var finalSR models.ServiceRequest
	db.First(&finalSR, 1)
	if finalSR.Status != "finished" || finalSR.FinishedAt == nil {
		t.Fatalf("finished debe setear finished_at: %+v", finalSR)
	}
	db.First(&techAfter, tech.ID)
	if !techAfter.Availability {
		t.Fatalf("finished debe liberar técnico (availability=true)")
	}
}

// technician_availability false → 422 'You are not available'
func TestAcceptUnavailableTechnician422(t *testing.T) {
	db, h := newRouter(t)
	client, _ := seedUser(t, db, "Cliente Ocup", "client.ocup@example.com", models.RoleClient)
	techUser, _ := seedUser(t, db, "Téc Ocup", "tech.ocup@example.com", models.RoleTechnician)

	// técnico ocupado
	tech := models.Technician{UserID: techUser.ID, Availability: false,
		Specialty: ptrStr("Mecánica general")}
	db.Create(&tech)

	svc := seedService(t, db, "Cambio de batería", 80000)
	veh := models.Vehicle{UserID: client.ID, Brand: "Renault", Model: "Sandero", Year: 2019,
		Plate: "OCU-001", FuelType: "gasoline", VehicleType: "car"}
	db.Create(&veh)
	db.Create(&models.ServiceRequest{UserID: client.ID, VehicleID: veh.ID, ServiceID: svc.ID,
		Latitude: 9.14, Longitude: -79.72, Status: "pending"})

	// registrar el técnico para su token
	u2, tToken := seedUser(t, db, "Téc Ocup2", "tech.ocup2@example.com", models.RoleTechnician)
	db.Create(&models.Technician{UserID: u2.ID, Availability: false, Specialty: ptrStr("X")})
	svc2 := seedService(t, db, "Servicio X", 50000)
	db.Create(&models.ServiceRequest{UserID: client.ID, VehicleID: veh.ID, ServiceID: svc2.ID,
		Latitude: 9.14, Longitude: -79.72, Status: "pending"})

	rec := doJSON(t, h, http.MethodPost, "/api/requests/2/accept", nil, tToken)
	if rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("accept sin disponibilidad esperaba 422, got %d: %s", rec.Code, rec.Body.String())
	}
	if got := extractJSONError(t, rec.Body.Bytes()); got != "You are not available" {
		t.Fatalf("error sin disponibilidad: %q", got)
	}
}

// show: cliente no dueño → 403; cliente dueño ve evidences/payment/user.
func TestServiceRequestShowAuthAndRelations(t *testing.T) {
	db, h := newRouter(t)
	clientA, atToken := seedUser(t, db, "Cliente A", "client.a@example.com", models.RoleClient)
	_, bToken := seedUser(t, db, "Cliente B", "client.b@example.com", models.RoleClient)

	vehicles := seedsForRequests(t, db)
	vehicles.veh = *seedVehicle(t, db, clientA.ID, "Toyota", "Yaris", 2021, "SVA-01")

	sr := models.ServiceRequest{UserID: clientA.ID, VehicleID: vehicles.veh.ID, ServiceID: vehicles.svc.ID,
		Latitude: 9.14, Longitude: -79.72, Status: "pending"}
	db.Create(&sr)

	// dueño: show trae evidences [] , payment null, user, technician null
	rec := doJSON(t, h, http.MethodGet, fmt.Sprintf("/api/requests/%d", sr.ID), nil, atToken)
	if rec.Code != http.StatusOK {
		t.Fatalf("show dueño esperaba 200, got %d: %s", rec.Code, rec.Body.String())
	}
	var out map[string]any
	mustUnmarshal(t, rec.Body.Bytes(), &out)
	evs, ok := out["evidences"]
	if !ok {
		t.Fatalf("show debe incluir 'evidences' (whenLoaded)")
	}
	if arr, isArr := evs.([]any); !isArr || len(arr) != 0 {
		t.Fatalf("evidences debe ser []: %v", evs)
	}
	if pay, ok := out["payment"]; !ok {
		t.Fatalf("show debe incluir 'payment'")
	} else if pay != nil {
		t.Fatalf("payment sin pago debe ser null: %v", pay)
	}
	if _, ok := out["user"]; !ok {
		t.Fatalf("show debe incluir 'user'")
	}
	if out["technician"] != nil {
		t.Fatalf("technician sin asignar debe ser null: %v", out["technician"])
	}

	// otro cliente → 403
	rec = doJSON(t, h, http.MethodGet, fmt.Sprintf("/api/requests/%d", sr.ID), nil, bToken)
	if rec.Code != http.StatusForbidden {
		t.Fatalf("show ajeno esperaba 403, got %d", rec.Code)
	}
}

func TestServiceRequestIndexRoleFilters(t *testing.T) {
	db, h := newRouter(t)
	clientA, aToken := seedUser(t, db, "Cliente A2", "client.a2@example.com", models.RoleClient)
	_ = clientA
	clientB, bToken := seedUser(t, db, "Cliente B2", "client.b2@example.com", models.RoleClient)
	adminUser, adminToken := seedUser(t, db, "Admin", "admin.req@example.com", models.RoleAdmin)
	_ = adminUser

	fx := seedsForRequests(t, db)
	veh := seedVehicle(t, db, clientB.ID, "Honda", "Civic", 2022, "IDX-01")
	db.Create(&models.ServiceRequest{UserID: clientB.ID, VehicleID: veh.ID, ServiceID: fx.svc.ID,
		Latitude: 9.14, Longitude: -79.72, Status: "pending"})

	// cliente ve solo las suyas (0 aquí)
	rec := doJSON(t, h, http.MethodGet, "/api/requests", nil, aToken)
	if rec.Code != http.StatusOK {
		t.Fatalf("index cliente esperaba 200, got %d", rec.Code)
	}
	arr := listData(t, rec.Body.Bytes())
	if len(arr) != 0 {
		t.Fatalf("cliente A no debe ver requests de B: %d items", len(arr))
	}

	// admin ve todo
	rec = doJSON(t, h, http.MethodGet, "/api/requests", nil, adminToken)
	arr = listData(t, rec.Body.Bytes())
	if len(arr) != 1 {
		t.Fatalf("admin debe ver 1 request: %d", len(arr))
	}

	// client cancel status update → válido
	adminCancel := struct {
		Request struct {
			Status string `json:"status"`
		} `json:"request"`
	}{}
	rec = doJSON(t, h, http.MethodPut, "/api/requests/1", map[string]any{"status": "cancelled"}, bToken)
	if rec.Code != http.StatusOK {
		t.Fatalf("cancel por cliente esperaba 200, got %d: %s", rec.Code, rec.Body.String())
	}
	mustUnmarshal(t, rec.Body.Bytes(), &adminCancel)
	if adminCancel.Request.Status != "cancelled" {
		t.Fatalf("status != cancelled: %+v", adminCancel)
	}

	// nuevo vehículo del cliente B para 2a request
	veh2 := seedVehicle(t, db, clientB.ID, "Ford", "Ranger", 2023, "IDX-02")
	sr2 := models.ServiceRequest{UserID: clientB.ID, VehicleID: veh2.ID, ServiceID: fx.svc.ID,
		Latitude: 9.14, Longitude: -79.72, Status: "pending"}
	db.Create(&sr2)

	// cliente on_way → 422 (validación por rol)
	rec = doJSON(t, h, http.MethodPut, fmt.Sprintf("/api/requests/%d", sr2.ID), map[string]any{"status": "on_way"}, bToken)
	if rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("client on_way esperaba 422, got %d", rec.Code)
	}

	// destroy de cliente → 403
	rec = doJSON(t, h, http.MethodDelete, fmt.Sprintf("/api/requests/%d", sr2.ID), nil, bToken)
	if rec.Code != http.StatusForbidden {
		t.Fatalf("destroy cliente esperaba 403, got %d", rec.Code)
	}

	// destroy admin → 200
	rec = doJSON(t, h, http.MethodDelete, fmt.Sprintf("/api/requests/%d", sr2.ID), nil, adminToken)
	if rec.Code != http.StatusOK {
		t.Fatalf("destroy admin esperaba 200, got %d: %s", rec.Code, rec.Body.String())
	}
}

// store con vehicle ajeno → 422 paridad Rule::exists(user_id).
func TestServiceRequestForeignVehicle422(t *testing.T) {
	db, h := newRouter(t)
	_, aToken := seedUser(t, db, "Cliente FV A", "client.fv.a@example.com", models.RoleClient)
	clientB, _ := seedUser(t, db, "Cliente FV B", "client.fv.b@example.com", models.RoleClient)

	fx := seedsForRequests(t, db)
	// vehicle de B, request de A
	vehB := seedVehicle(t, db, clientB.ID, "Chevrolet", "Spin", 2021, "FVB-9")

	rec := doJSON(t, h, http.MethodPost, "/api/requests", map[string]any{
		"vehicle_id": vehB.ID, "service_id": fx.svc.ID,
		"latitude": 9.1, "longitude": -79.7,
	}, aToken)
	if rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("vehicle ajeno esperaba 422, got %d: %s", rec.Code, rec.Body.String())
	}
	var errs struct {
		Errors map[string][]string `json:"errors"`
	}
	mustUnmarshal(t, rec.Body.Bytes(), &errs)
	if _, ok := errs.Errors["vehicle_id"]; !ok {
		t.Fatalf("errors.vehicle_id requerido: %+v", errs)
	}
}

// ---------- Technicians ----------

func TestTechnicianIndexOnlyAvailable(t *testing.T) {
	db, h := newRouter(t)
	u1, _ := seedUser(t, db, "Tech Disp", "tech.disp@example.com", models.RoleTechnician)
	u2, _ := seedUser(t, db, "Tech Ocupado", "tech.ocupado@example.com", models.RoleTechnician)
	db.Create(&models.Technician{UserID: u1.ID, Availability: true, Specialty: ptrStr("A")})
	db.Create(&models.Technician{UserID: u2.ID, Availability: false, Specialty: ptrStr("B")})

	// requiere sesión
	_, regToken := seedUser(t, db, "Consultor", "consultor@x.com", models.RoleClient)
	rec := doJSON(t, h, http.MethodGet, "/api/technicians", nil, "")
	if rec.Code == http.StatusOK {
		t.Fatalf("sin token debe 401, got %d", rec.Code)
	}

	rec = doJSON(t, h, http.MethodGet, "/api/technicians", nil, regToken)
	if rec.Code != http.StatusOK {
		t.Fatalf("index esperaba 200, got %d: %s", rec.Code, rec.Body.String())
	}
	arr := listData(t, rec.Body.Bytes())
	if len(arr) != 1 {
		t.Fatalf("solo technician disponible: %d", len(arr))
	}
	if arr[0]["user"] == nil {
		t.Fatalf("user embebida requerida (load('user'))")
	}
}

// nearby PostGIS: radio, distance ORDER y exclute sin ubicación.
func TestTechnicianNearbyPostGIS(t *testing.T) {
	db, h := newRouter(t)
	consult, regToken := seedUser(t, db, "Consultor Near", "consultor.near@x.com", models.RoleClient)
	_ = consult

	// Técnicos: 2 cerca (Bogotá) 1 lejos (Cali ~300km) y 1 sinubicación
	createTech := func(name, email string, lat, lon *float64) {
		t.Helper()
		u, _ := seedUser(t, db, name, email, models.RoleTechnician)
		tc := models.Technician{UserID: u.ID, Availability: true, Specialty: ptrStr("S")}
		tc.Latitude = lat
		tc.Longitude = lon
		if err := db.Create(&tc).Error; err != nil {
			t.Fatalf("seed tech: %v", err)
		}
	}
	bogotaLat, bogotaLon := 4.711040, -74.072092
	caliLat, caliLon := 3.451621, -76.531985
	createTech("Near A", "near.a@tech.com", &bogotaLat, &bogotaLon)
	createTech("Near B", "near.b@tech.com", ptrF(4.72), ptrF(-74.06))
	createTech("Far C", "far.c@tech.com", &caliLat, &caliLon)
	createTech("NoLoc D", "noloc.d@tech.com", nil, nil)

	rec := doJSON(t, h, http.MethodGet, "/api/technicians/nearby?latitude=4.71&longitude=-74.07", nil, regToken)
	if rec.Code != http.StatusOK {
		t.Fatalf("nearby esperaba 200, got %d: %s", rec.Code, rec.Body.String())
	}
	arr := listData(t, rec.Body.Bytes())
	if len(arr) != 2 {
		t.Fatalf("radio default (50km) debe traer 2 técnicos, got %d", len(arr))
	}

	// radio 500 trae a Cali (300km) también → 3
	rec = doJSON(t, h, http.MethodGet, "/api/technicians/nearby?latitude=4.71&longitude=-74.07&radius=500", nil, regToken)
	arr = listData(t, rec.Body.Bytes())
	if len(arr) != 3 {
		t.Fatalf("radio 500 debe traer 3 técnicos, got %d", len(arr))
	}

	// sin lat/long → 422
	rec = doJSON(t, h, http.MethodGet, "/api/technicians/nearby", nil, regToken)
	if rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("nearby sin lat esperaba 422, got %d", rec.Code)
	}
}

func TestTechnicianUpdateLocationStatus(t *testing.T) {
	db, h := newRouter(t)
	u, token := seedUser(t, db, "Tech Geo", "tech.geo@example.com", models.RoleTechnician)
	tech := models.Technician{UserID: u.ID, Availability: true, Specialty: ptrStr("Geo")}
	db.Create(&tech)

	// location propio
	rec := doJSON(t, h, http.MethodPut, "/api/technicians/1/location", map[string]any{
		"latitude": 9.142789, "longitude": -79.725510,
	}, token)
	if rec.Code != http.StatusOK {
		t.Fatalf("location esperaba 200, got %d: %s", rec.Code, rec.Body.String())
	}
	var loc struct {
		Message    string `json:"message"`
		Technician struct {
			Latitude  string `json:"latitude"`
			Longitude string `json:"longitude"`
		} `json:"technician"`
	}
	mustUnmarshal(t, rec.Body.Bytes(), &loc)
	if loc.Message != "Location updated successfully" {
		t.Fatalf("message location: %q", loc.Message)
	}

	// columna generada geography
	var cnt int64
	db.Raw("SELECT COUNT(*) FROM technicians WHERE location IS NOT NULL").Scan(&cnt)
	if cnt != 1 {
		t.Fatalf("columna generada location no existe o no calcula: %d", cnt)
	}
	// PostGIS: el técnico esté dentro de 5 km de si mismo
	var within int64
	db.Raw("SELECT COUNT(*) FROM technicians WHERE ST_DWithin(location, ST_MakePoint(-79.725510, 9.142789)::geography, 5000)").Scan(&within)
	if within != 1 {
		t.Fatalf("ST_DWithin no encuentra el técnico propio: %d", within)
	}

	// status toggle
	rec = doJSON(t, h, http.MethodPut, "/api/technicians/1/status", map[string]any{
		"availability": false,
	}, token)
	if rec.Code != http.StatusOK {
		t.Fatalf("status esperaba 200, got %d, %s", rec.Code, rec.Body.String())
	}
	var techAfter models.Technician
	db.First(&techAfter, 1)
	if techAfter.Availability {
		t.Fatalf("status=false no persistido")
	}

	// otro usuario → 403 (owner check)
	_, otherToken := seedUser(t, db, "Otro", "otro.x@example.com", models.RoleClient)
	rec = doJSON(t, h, http.MethodPut, "/api/technicians/1/location", map[string]any{
		"latitude": 1.0, "longitude": 1.0,
	}, otherToken)
	if rec.Code != http.StatusForbidden {
		t.Fatalf("location ajeno esperaba 403, got %d", rec.Code)
	}
}

// ---------- fixture de service_requests ----------

type reqFixture struct {
	veh models.Vehicle
	svc models.Service
}

func seedsForRequests(t *testing.T, db *gorm.DB) reqFixture {
	t.Helper()
	svc := seedService(t, db, "Mantenimiento preventivo", 120000)
	return reqFixture{svc: *svc}
}

// seedVehicle crea el vehículo directo en DB y lo retorna.
func seedVehicle(t *testing.T, db *gorm.DB, userID int64, brand, model string, year int, plate string) *models.Vehicle {
	t.Helper()
	v := models.Vehicle{UserID: userID, Brand: brand, Model: model, Year: year,
		Plate: plate, FuelType: "gasoline", VehicleType: "car"}
	if err := db.Create(&v).Error; err != nil {
		t.Fatalf("seed vehicle: %v", err)
	}
	return &v
}

// ---------- helpers compartidos de tests ----------

func ptrStr(s string) *string { return &s }
func ptrF(f float64) *float64 { return &f }

func mustUnmarshal(t *testing.T, data []byte, out any) {
	t.Helper()
	if err := json.Unmarshal(data, out); err != nil {
		t.Fatalf("cuerpo no es JSON válido: %v: %s", err, string(data))
	}
}

// listData desenvuelve el envelope {"data":[...]} de las colecciones Laravel.
func listData(t *testing.T, data []byte) []map[string]any {
	t.Helper()
	var env struct {
		Data []map[string]any `json:"data"`
	}
	if err := json.Unmarshal(data, &env); err != nil {
		t.Fatalf("cuerpo no es JSON válido: %v", err)
	}
	return env.Data
}

func extractJSONError(t *testing.T, data []byte) string {
	t.Helper()
	var out struct {
		Error   string `json:"error"`
		Message string `json:"message"`
	}
	if err := json.Unmarshal(data, &out); err != nil {
		t.Fatalf("JSON inválido esperando error: %v", err)
	}
	if out.Error != "" {
		return out.Error
	}
	return out.Message
}
