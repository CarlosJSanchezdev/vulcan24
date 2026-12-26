package handlers_test

import (
	"crypto/sha256"
	"encoding/hex"
	"fmt"
	"net/http"
	"strconv"
	"testing"

	"gorm.io/gorm"

	"github.com/roadassist/backend/internal/models"
)

// ---------- Payments (show + callback, paridad de la suite Laravel) ----------
// store NO se prueba contra la red: la suite Laravel tampoco (usaría mock).
// Con llaves vacías el WompiService devuelvo errPayment → 422.

func finishedRequest(t *testing.T, db *gorm.DB, userID int64) *models.ServiceRequest {
	t.Helper()
	veh := seedVehicle(t, db, userID, "Kia", "Rio", 2021, "PAY-01")
	svc := seedService(t, db, "Grúa", 150000)
	sr := models.ServiceRequest{UserID: userID, VehicleID: veh.ID, ServiceID: svc.ID,
		Latitude: 9.14, Longitude: -79.72, Status: "finished", TotalPrice: ptrF(205000)}
	db.Create(&sr)
	return &sr
}

func seedPayment(t *testing.T, db *gorm.DB, sr *models.ServiceRequest) *models.Payment {
	t.Helper()
	p := models.Payment{ServiceRequestID: sr.ID, Method: models.MethodCreditCard,
		Amount: 205000, Status: models.PaymentPending,
		TransactionID: strUint("REQ-1-TESTREF01"), PaymentGateway: "wompi"}
	db.Create(&p)
	return &p
}

func strUint(s string) *string { return &s }

func TestPaymentStoreWithoutWompiKeys422(t *testing.T) {
	db, h := newRouter(t)
	client, cToken := seedUser(t, db, "Cliente Pay", "client.pay@example.com", models.RoleClient)

	sr := finishedRequest(t, db, client.ID)

	rec := doJSON(t, h, http.MethodPost, "/api/payments", map[string]any{
		"service_request_id": sr.ID, "method": "credit_card",
	}, cToken)
	// Wompi sin llaves → error gateway → 422 (paridad de mensaje PHP)
	if rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("store sin llaves esperaba 422, got %d: %s", rec.Code, rec.Body.String())
	}

	// method inválido → 422 por FormRequest
	rec = doJSON(t, h, http.MethodPost, "/api/payments", map[string]any{
		"service_request_id": sr.ID, "method": "tripay",
	}, cToken)
	if rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("method inválida esperaba 422, got %d: %s", rec.Code, rec.Body.String())
	}

	// vehicle ajeno: request de otro usuario → FormRequest exists(user_id) 422
	other, oToken := seedUser(t, db, "Cliente PayB", "client.payB@example.com", models.RoleClient)
	_ = other
	rec = doJSON(t, h, http.MethodPost, "/api/payments", map[string]any{
		"service_request_id": sr.ID, "method": "credit_card",
	}, oToken)
	if rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("request ajena esperaba 422 por validación, got %d", rec.Code)
	}
}

func TestPaymentShowAuth(t *testing.T) {
	db, h := newRouter(t)
	client, cToken := seedUser(t, db, "Cliente Show Pay", "client.showpay@example.com", models.RoleClient)
	other, oToken := seedUser(t, db, "Cliente Show Pay B", "client.showpayb@example.com", models.RoleClient)
	_ = other
	admin, aToken := seedUser(t, db, "Admin Show Pay", "admin.showpay@example.com", models.RoleAdmin)
	_ = admin

	sr := finishedRequest(t, db, client.ID)
	pay := seedPayment(t, db, sr)

	rec := doJSON(t, h, http.MethodGet, fmt.Sprintf("/api/payments/%d", pay.ID), nil, cToken)
	if rec.Code != http.StatusOK {
		t.Fatalf("show owner esperaba 200, got %d", rec.Code)
	}
	var out struct {
		Payment struct {
			ID             int64   `json:"id"`
			Amount         float64 `json:"amount"`
			Status         string  `json:"status"`
			PaymentGateway string  `json:"payment_gateway"`
		} `json:"-"`
	}
	var raw map[string]any
	mustUnmarshal(t, rec.Body.Bytes(), &raw)
	if raw["payment_gateway"] != "wompi" || raw["status"] != "pending" {
		t.Fatalf("payment fields: %v", raw)
	}
	_ = out

	rec = doJSON(t, h, http.MethodGet, fmt.Sprintf("/api/payments/%d", pay.ID), nil, aToken)
	if rec.Code != http.StatusOK {
		t.Fatalf("show admin esperaba 200, got %d", rec.Code)
	}
	rec = doJSON(t, h, http.MethodGet, fmt.Sprintf("/api/payments/%d", pay.ID), nil, oToken)
	if rec.Code != http.StatusForbidden {
		t.Fatalf("show ajeno esperaba 403, got %d", rec.Code)
	}
	rec = doJSON(t, h, http.MethodGet, "/api/payments/99999", nil, cToken)
	if rec.Code != http.StatusNotFound {
		t.Fatalf("show inexistente esperaba 404, got %d", rec.Code)
	}
}

// wompiEvent construye un webhook firmado con el mismo algoritmo que Wompi:
// checksum = SHA256(concat(properties) + timestamp + events_secret).
// `checksumOverride` permite forzar un checksum inválido en los casos negativos.
func wompiEvent(t *testing.T, txID, status string, timestamp int64, checksumOverride string) map[string]any {
	t.Helper()
	properties := []string{"transaction.id", "transaction.status"}
	concat := txID + status + strconv.FormatInt(timestamp, 10) + "test_events_secret"
	sum := sha256.Sum256([]byte(concat))
	checksum := checksumOverride
	if checksum == "" {
		checksum = hex.EncodeToString(sum[:])
	}
	return map[string]any{
		"event": "transaction.updated",
		"data": map[string]any{"transaction": map[string]any{
			"id": txID, "status": status, "amount_in_cents": 205000,
		}},
		"signature": map[string]any{"checksum": checksum, "properties": properties},
		"timestamp": timestamp,
		"sent_at":   "2026-01-01T00:00:00.000Z",
	}
}

// El callback solo actualiza pagos si la firma del evento es válida (S1 del
// informe de seguridad). Sin firma no se puede marcar un pago como pagado.
func TestPaymentCallbackRequiresSignature(t *testing.T) {
	db, h := newRouter(t)
	client, _ := seedUser(t, db, "Cliente Cb", "client.cb@example.com", models.RoleClient)

	sr := finishedRequest(t, db, client.ID)
	pay := seedPayment(t, db, sr)
	tx := *pay.TransactionID

	// 1) Sin firma → 401 y el pago NO cambia.
	unsigned := map[string]any{
		"event": "transaction.updated",
		"data": map[string]any{"transaction": map[string]any{
			"id": tx, "status": "APPROVED",
		}},
		"signature": map[string]any{"properties": []string{"transaction.id", "transaction.status"}},
		"timestamp": 1700000000,
	}
	rec := doJSON(t, h, http.MethodPost, "/api/payments/callback", unsigned, "")
	if rec.Code != http.StatusUnauthorized {
		t.Fatalf("sin firma esperaba 401, got %d: %s", rec.Code, rec.Body.String())
	}
	var pAfter models.Payment
	db.First(&pAfter, pay.ID)
	if pAfter.Status != models.PaymentPending {
		t.Fatalf("sin firma no debe actualizar, status=%q", pAfter.Status)
	}

	// 2) Checksum inválido → 401.
	rec = doJSON(t, h, http.MethodPost, "/api/payments/callback",
		wompiEvent(t, tx, "APPROVED", 1700000000, "deadbeef"), "")
	if rec.Code != http.StatusUnauthorized {
		t.Fatalf("checksum inválido esperaba 401, got %d", rec.Code)
	}

	// 3) Firma válida → 200 y completed.
	rec = doJSON(t, h, http.MethodPost, "/api/payments/callback",
		wompiEvent(t, tx, "APPROVED", 1700000000, ""), "")
	if rec.Code != http.StatusOK {
		t.Fatalf("firma válida esperaba 200, got %d: %s", rec.Code, rec.Body.String())
	}
	db.First(&pAfter, pay.ID)
	if pAfter.Status != models.PaymentCompleted {
		t.Fatalf("APPROVED → completed, got %q", pAfter.Status)
	}

	// 4) DECLINED → failed.
	rec = doJSON(t, h, http.MethodPost, "/api/payments/callback",
		wompiEvent(t, tx, "DECLINED", 1700000001, ""), "")
	db.First(&pAfter, pay.ID)
	if pAfter.Status != models.PaymentFailed {
		t.Fatalf("DECLINED → failed, got %q", pAfter.Status)
	}

	// 5) Transacción desconocida con firma válida → 404.
	rec = doJSON(t, h, http.MethodPost, "/api/payments/callback",
		wompiEvent(t, "NOPE-1234", "APPROVED", 1700000002, ""), "")
	if rec.Code != http.StatusNotFound {
		t.Fatalf("desconocida esperaba 404, got %d", rec.Code)
	}
}

// ---------- Ratings ----------

func TestRatingFlowAndAvgRecalc(t *testing.T) {
	db, h := newRouter(t)
	client, cToken := seedUser(t, db, "Cliente Rate", "client.rate@example.com", models.RoleClient)
	techUser, _ := seedUser(t, db, "Téc Rate", "tech.rate@example.com", models.RoleTechnician)
	tech := models.Technician{UserID: techUser.ID, Availability: true, Rating: 0,
		Specialty: ptrStr("Rate")}
	db.Create(&tech)

	veh := seedVehicle(t, db, client.ID, "Toyota", "Hilux", 2022, "RATE-1")
	svc := seedService(t, db, "Reparación de pinchazos", 60000)
	sr := models.ServiceRequest{UserID: client.ID, VehicleID: veh.ID, ServiceID: svc.ID,
		Latitude: 9.14, Longitude: -79.72, Status: "in_progress", TechnicianID: &tech.ID}
	db.Create(&sr)

	// in_progress → 422
	rec := doJSON(t, h, http.MethodPost, "/api/ratings", map[string]any{
		"service_request_id": sr.ID, "score": 5,
	}, cToken)
	if rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("rate sin finished esperaba 422: %d", rec.Code)
	}
	if got := extractJSONError(t, rec.Body.Bytes()); got != "Service must be finished to rate" {
		t.Fatalf("error rate sin finished: %q", got)
	}

	// finished → 201
	db.Model(&models.ServiceRequest{}).Where("id = ?", sr.ID).Update("status", "finished")
	rec = doJSON(t, h, http.MethodPost, "/api/ratings", map[string]any{
		"service_request_id": sr.ID, "score": 4, "comment": "Buen servicio",
	}, cToken)
	if rec.Code != http.StatusCreated {
		t.Fatalf("rate esperaba 201, got %d: %s", rec.Code, rec.Body.String())
	}
	var out struct {
		Message string `json:"message"`
		Rating  struct {
			ID    int64 `json:"id"`
			Score int   `json:"score"`
		} `json:"rating"`
	}
	mustUnmarshal(t, rec.Body.Bytes(), &out)
	if out.Message != "Rating submitted successfully" || out.Rating.Score != 4 {
		t.Fatalf("rating body: %+v", out)
	}

	// avg recalculado = 4.00
	var techAfter models.Technician
	db.First(&techAfter, tech.ID)
	if techAfter.Rating < 3.99 || techAfter.Rating > 4.01 {
		t.Fatalf("rating técnico debe ~4.0: %v", techAfter.Rating)
	}

	// repetida → 'Service already rated'
	rec = doJSON(t, h, http.MethodPost, "/api/ratings", map[string]any{
		"service_request_id": sr.ID, "score": 5,
	}, cToken)
	if rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("rating dup esperaba 422: %d", rec.Code)
	}
	if got := extractJSONError(t, rec.Body.Bytes()); got != "Service already rated" {
		t.Fatalf("error dup rating: %q", got)
	}

	// score fuera de rango
	db.Model(&models.ServiceRequest{}).Where("id = ?", sr.ID).
		Updates(map[string]any{"status": "in_progress"}) // para no chocar con dup
	db.Where("service_request_id = ?", sr.ID).Delete(&models.Rating{})
	db.Model(&models.ServiceRequest{}).Where("id = ?", sr.ID).Update("status", "finished")
	rec = doJSON(t, h, http.MethodPost, "/api/ratings", map[string]any{
		"service_request_id": sr.ID, "score": 6,
	}, cToken)
	if rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("score 6 esperaba 422: %d", rec.Code)
	}

	// no dueño → 403
	other, oToken := seedUser(t, db, "Otro Rate", "otro.rate@example.com", models.RoleClient)
	_ = other
	db.Where("service_request_id = ?", sr.ID).Delete(&models.Rating{})
	rec = doJSON(t, h, http.MethodPost, "/api/ratings", map[string]any{
		"service_request_id": sr.ID, "score": 3,
	}, oToken)
	if rec.Code != http.StatusForbidden {
		t.Fatalf("rate ajeno esperaba 403: %d", rec.Code)
	}
}

// ---------- Users (admin) ----------

func TestUsersAdminAndRoleGuard(t *testing.T) {
	db, h := newRouter(t)
	admin, aToken := seedUser(t, db, "Admin Users", "admin.users@example.com", models.RoleAdmin)
	clientB, cBToken := seedUser(t, db, "Cliente Users", "client.users@example.com", models.RoleClient)

	// index solo admin
	rec := doJSON(t, h, http.MethodGet, "/api/users", nil, cBToken)
	if rec.Code != http.StatusForbidden {
		t.Fatalf("users como cliente esperaba 403, got %d", rec.Code)
	}
	rec = doJSON(t, h, http.MethodGet, "/api/users", nil, aToken)
	if rec.Code != http.StatusOK {
		t.Fatalf("users como admin esperaba 200, got %d: %s", rec.Code, rec.Body.String())
	}
	var wrap struct {
		Data []struct {
			ID           int64  `json:"id"`
			Email        string `json:"email"`
			Role         string `json:"role"`
			TechnicianID *int64 `json:"technician_id"`
		} `json:"data"`
	}
	mustUnmarshal(t, rec.Body.Bytes(), &wrap)
	if len(wrap.Data) != 2 {
		t.Fatalf("users count: %d", len(wrap.Data))
	}
	if wrap.Data[0].Role != "admin" || wrap.Data[1].Role != "client" {
		t.Fatalf("roles en index: %+v", wrap.Data)
	}

	// ascender a técnico: perfil Technician autogenerado
	rec = doJSON(t, h, http.MethodPut, fmt.Sprintf("/api/users/%d/role", clientB.ID),
		map[string]any{"role": "technician"}, aToken)
	if rec.Code != http.StatusOK {
		t.Fatalf("update role esperaba 200, got %d: %s", rec.Code, rec.Body.String())
	}
	var upd struct {
		Message string `json:"message"`
		User    struct {
			Role         string `json:"role"`
			TechnicianID *int64 `json:"technician_id"`
		} `json:"user"`
	}
	mustUnmarshal(t, rec.Body.Bytes(), &upd)
	if upd.Message != "Role updated successfully" || upd.User.Role != "technician" {
		t.Fatalf("role update: %+v", upd)
	}
	if upd.User.TechnicianID == nil {
		t.Fatalf("perfil Technician debe crearse por updateRole")
	}
	var techB models.Technician
	db.First(&techB, *upd.User.TechnicianID)
	if techB.Availability {
		t.Fatalf("Technician creado con availability=false")
	}

	// segundo admin para que exista 2 admins (se puede auto-degradar)
	otherAdmin, oaToken := seedUser(t, db, "Admin Two Users", "admin2.users@example.com", models.RoleAdmin)
	rec = doJSON(t, h, http.MethodPut, fmt.Sprintf("/api/users/%d/role", otherAdmin.ID),
		map[string]any{"role": "client"}, oaToken)
	if rec.Code != http.StatusOK {
		t.Fatalf("degradar segundo admin esperaba 200 (estando otro), got %d: %s",
			rec.Code, rec.Body.String())
	}

	// último admin se auto-degrada → 403 (guard)
	rec = doJSON(t, h, http.MethodPut, fmt.Sprintf("/api/users/%d/role", admin.ID),
		map[string]any{"role": "client"}, aToken)
	if rec.Code != http.StatusForbidden {
		t.Fatalf("auto-degradación último admin esperaba 403, got %d: %s", rec.Code, rec.Body.String())
	}
	if got := extractJSONError(t, rec.Body.Bytes()); got != "No puedes degradar al último administrador. Crea otro admin primero." {
		t.Fatalf("guard message: %q", got)
	}

	// rol inválido → 422
	rec = doJSON(t, h, http.MethodPut, fmt.Sprintf("/api/users/%d/role", otherAdmin.ID),
		map[string]any{"role": "superadmin"}, aToken)
	if rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("rol inválido esperaba 422, got %d", rec.Code)
	}
}

// ---------- FCM token ----------

func TestFCMUpdateToken(t *testing.T) {
	db, h := newRouter(t)
	_, token := seedUser(t, db, "Cli FCM", "cli.fcm@example.com", models.RoleClient)

	rec := doJSON(t, h, http.MethodPost, "/api/fcm/update-token", map[string]any{
		"fcm_token": "token-xyz",
	}, token)
	if rec.Code != http.StatusOK {
		t.Fatalf("update token esperaba 200, got %d: %s", rec.Code, rec.Body.String())
	}
	var u models.User
	db.Where("email = ?", "cli.fcm@example.com").First(&u)
	if u.FCMToken == nil || *u.FCMToken != "token-xyz" {
		t.Fatalf("fcm_token no guardado: %v", u.FCMToken)
	}

	// sin token → 422
	rec = doJSON(t, h, http.MethodPost, "/api/fcm/update-token", map[string]any{}, token)
	if rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("sin fcm_token esperaba 422, got %d", rec.Code)
	}
}
