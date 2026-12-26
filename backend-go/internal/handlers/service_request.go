package handlers

import (
	"bytes"
	"encoding/base64"
	"errors"
	"net/http"
	"strings"
	"time"

	"gorm.io/gorm"
	"gorm.io/gorm/clause"

	"github.com/roadassist/backend/internal/dto"
	"github.com/roadassist/backend/internal/httpx"
	"github.com/roadassist/backend/internal/middleware"
	"github.com/roadassist/backend/internal/models"
	"github.com/roadassist/backend/internal/services"
)

// ServiceRequestHandler — paridad de ServiceRequestController.
// Rutas: /requests (apiResource) + POST /requests/{id}/accept.
// Sin auto-asignación en store (Sprint 8); FCM vía Notifier (hook de fase).
type ServiceRequestHandler struct {
	db         *gorm.DB
	assignment *services.TechnicianAssignment
	notify     services.Notifier
}

func NewServiceRequestHandler(db *gorm.DB, assignment *services.TechnicianAssignment,
	notify services.Notifier) *ServiceRequestHandler {
	return &ServiceRequestHandler{db: db, assignment: assignment, notify: notify}
}

// resource — ServiceRequestResource en JSON (keys según whenLoaded).
func serviceRequestResource(sr *models.ServiceRequest) map[string]any {
	b := dto.ServiceRequestResourceBuilder{Item: *sr}
	return b.Build()
}

func serviceRequestResources(items []models.ServiceRequest) []map[string]any {
	out := make([]map[string]any, 0, len(items))
	for i := range items {
		out = append(out, serviceRequestResource(&items[i]))
	}
	return out
}

func (h *ServiceRequestHandler) Index(w http.ResponseWriter, r *http.Request) {
	u := middleware.UserFromCtx(r)
	if u == nil {
		httpx.Unauthenticated(w)
		return
	}

	q := h.db.WithContext(r.Context()).Model(&models.ServiceRequest{}).
		Order("id DESC")

	// Relaciones eager-loaded por rol (paridad ServiceRequestController@index).
	var loaded []string
	switch u.Role {
	case models.RoleClient:
		loaded = []string{"vehicle", "service", "technician"}
		// `technician.user` para que el cliente pueda ver el NOMBRE de su técnico:
		// TechnicianResource solo incluye `user` si la relación anidada está cargada.
		q = q.Preload("Vehicle").Preload("Service").Preload("Technician.User").
			Where("user_id = ?", u.ID)
	case models.RoleTechnician:
		if u.Technician == nil {
			// PHP rompería en null→fatal; degradar a lista vacía (envelope).
			httpx.JSON(w, http.StatusOK, map[string]any{"data": []any{}})
			return
		}
		loaded = []string{"vehicle", "service", "user", "technician"}
		q = q.Preload("Vehicle").Preload("Service").Preload("User").Preload("Technician").
			Where("technician_id = ? OR (technician_id IS NULL AND status = ?)",
				u.Technician.ID, models.StatusPending)
	case models.RoleAdmin:
		loaded = []string{"vehicle", "service", "technician", "user"}
		q = q.Preload("Vehicle").Preload("Service").Preload("Technician").Preload("User")
	default: // service_center → collect()
		httpx.JSON(w, http.StatusOK, map[string]any{"data": []any{}})
		return
	}

	var items []models.ServiceRequest
	if err := q.Find(&items).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}
	for i := range items {
		items[i].MarkLoaded(loaded...)
	}
	// Laravel: ServiceRequestResource::collection → {"data":[...]}.
	httpx.JSON(w, http.StatusOK, map[string]any{"data": serviceRequestResources(items)})
}

type storeRequest struct {
	VehicleID   *int64     `json:"vehicle_id"`
	ServiceID   *int64     `json:"service_id"`
	Latitude    *float64   `json:"latitude"`
	Longitude   *float64   `json:"longitude"`
	Notes       *string    `json:"notes"`
	ScheduledAt *time.Time `json:"scheduled_at"`
}

func (h *ServiceRequestHandler) Store(w http.ResponseWriter, r *http.Request) {
	u := middleware.UserFromCtx(r)
	if u == nil {
		httpx.Unauthenticated(w)
		return
	}

	var in storeRequest
	if err := decodeJSON(r, &in); err != nil {
		httpx.Error(w, http.StatusUnprocessableEntity, "Datos inválidos")
		return
	}

	errs := map[string][]string{}
	add := func(field, msg string) { errs[field] = append(errs[field], msg) }

	// required|exists(vehicles,id where user_id=remitente)
	if in.VehicleID == nil {
		add("vehicle_id", "El campo vehiculo es obligatorio.")
	} else {
		var cnt int64
		h.db.WithContext(r.Context()).Model(&models.Vehicle{}).
			Where("id = ? AND user_id = ?", *in.VehicleID, u.ID).Count(&cnt)
		if cnt == 0 {
			add("vehicle_id", "El vehiculo seleccionado no es válido.")
		}
	}
	if in.ServiceID == nil {
		add("service_id", "El campo servicio es obligatorio.")
	} else {
		var cnt int64
		h.db.WithContext(r.Context()).Model(&models.Service{}).
			Where("id = ?", *in.ServiceID).Count(&cnt)
		if cnt == 0 {
			add("service_id", "El servicio seleccionado no es válido.")
		}
	}
	if in.Latitude == nil {
		add("latitude", "El campo latitude es obligatorio.")
	} else if in.Longitude == nil {
		add("longitude", "El campo longitude es obligatorio.")
	}
	// nullable|date|after:now (mensaje Laravel "after" genérico)
	if in.ScheduledAt != nil && !in.ScheduledAt.After(time.Now()) {
		add("scheduled_at", "El campo scheduled at debe ser una fecha posterior a ahora.")
	}
	if len(errs) > 0 {
		httpx.ValidationErrors(w, errs)
		return
	}

	sr := models.ServiceRequest{
		UserID:      u.ID,
		VehicleID:   *in.VehicleID,
		ServiceID:   *in.ServiceID,
		Latitude:    *in.Latitude,
		Longitude:   *in.Longitude,
		Status:      models.StatusPending,
		Notes:       in.Notes,
		ScheduledAt: in.ScheduledAt,
	}
	if err := h.db.WithContext(r.Context()).Omit("User", "Vehicle", "Service", "Technician").Create(&sr).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}

	// $serviceRequest->load(['vehicle', 'service', 'technician'])
	h.loadInto(r, &sr, "Vehicle", "Service", "Technician")
	sr.MarkLoaded("vehicle", "service", "technician")

	httpx.JSON(w, http.StatusCreated, map[string]any{
		"message": "Service request created successfully",
		"request": serviceRequestResource(&sr),
	})
}

func (h *ServiceRequestHandler) Show(w http.ResponseWriter, r *http.Request) {
	u := middleware.UserFromCtx(r)
	if u == nil {
		httpx.Unauthenticated(w)
		return
	}

	sr, ok := h.findByParam(w, r)
	if !ok {
		return
	}

	// Paridad show(): cliente dueño / técnico asignado / admin.
	authorized := u.Role == models.RoleAdmin
	if u.Role == models.RoleClient {
		authorized = sr.UserID == u.ID
	} else if u.Role == models.RoleTechnician {
		// $serviceRequest->technician_id !== $user->technician->id
		if u.Technician == nil {
			httpx.Error(w, http.StatusForbidden, "Unauthorized")
			return
		}
		authorized = sr.TechnicianID != nil && *sr.TechnicianID == u.Technician.ID
	}
	if !authorized {
		httpx.Error(w, http.StatusForbidden, "Unauthorized")
		return
	}

	// `technician.user` para que el cliente vea el nombre de su técnico en la
	// línea "Técnico asignado" de la trazabilidad.
	h.loadInto(r, sr, "Vehicle", "Service", "Technician.User", "User", "Evidences", "Payment")
	sr.MarkLoaded("vehicle", "service", "technician", "user", "evidences", "payment")

	httpx.JSON(w, http.StatusOK, serviceRequestResource(sr))
}

type updateRequest struct {
	Status *string `json:"status"`
	Notes  *string `json:"notes"`
	// technician_id/total_price solo relevantes para admin (validated cast)
	TotalPrice *float64 `json:"total_price"`
}

func (h *ServiceRequestHandler) Update(w http.ResponseWriter, r *http.Request) {
	u := middleware.UserFromCtx(r)
	if u == nil {
		httpx.Unauthenticated(w)
		return
	}

	sr, ok := h.findByParam(w, r)
	if !ok {
		return
	}

	var in updateRequest
	if err := decodeJSON(r, &in); err != nil {
		httpx.Error(w, http.StatusUnprocessableEntity, "Datos inválidos")
		return
	}

	isAdmin := u.Role == models.RoleAdmin
	isClient := u.Role == models.RoleClient && sr.UserID == u.ID
	isTech := u.Role == models.RoleTechnician && u.Technician != nil &&
		sr.TechnicianID != nil && *sr.TechnicianID == u.Technician.ID
	if !isAdmin && !isClient && !isTech {
		// FormRequest::authorize() false → {"message":"This action is unauthorized."}
		httpx.JSON(w, http.StatusForbidden, map[string]string{
			"message": "this action is unauthorized.",
		})
		return
	}

	// Validación del status por rol (reglas dinámicas del FormRequest).
	if in.Status != nil {
		if isTech {
			ok := false
			for _, s := range models.TechnicianStatuses() {
				if s == *in.Status {
					ok = true
					break
				}
			}
			if !ok {
				httpx.Error(w, http.StatusUnprocessableEntity, "Invalid status transition")
				return
			}
		} else if isClient {
			if *in.Status != models.StatusCancelled {
				httpx.ValidationErrors(w, httpx.SingleError("status",
					"El campo status no es válido para el rol actual."))
				return
			}
		} else {
			ok := false
			for _, s := range models.ValidStatuses() {
				if s == *in.Status {
					ok = true
					break
				}
			}
			if !ok {
				httpx.ValidationErrors(w, httpx.SingleError("status",
					"El campo status seleccionado no es válido."))
				return
			}
		}
	}

	// $data = validated(): cliente solo status; técnico solo status;
	// admin status/notes/total_price.
	patch := map[string]any{}
	if in.Status != nil {
		patch["status"] = *in.Status
	}
	if in.Notes != nil && (isClient || isAdmin) {
		patch["notes"] = *in.Notes
	}
	if isAdmin && in.TotalPrice != nil {
		patch["total_price"] = *in.TotalPrice
	}

	if len(patch) > 0 {
		if err := h.db.WithContext(r.Context()).Model(&models.ServiceRequest{}).
			Where("id = ?", sr.ID).Updates(patch).Error; err != nil {
			httpx.Error(w, http.StatusInternalServerError, "Error interno")
			return
		}
	}

	if in.Status != nil {
		// FCM hook (fase 5 real): paridad notifyServiceStatusChanged
		h.notify.NotifyServiceStatusChanged(r.Context(), sr.UserID, sr.ID, *in.Status)

		if *in.Status == models.StatusFinished && sr.FinishedAt == nil {
			now := time.Now()
			_ = h.db.WithContext(r.Context()).Model(&models.ServiceRequest{}).
				Where("id = ?", sr.ID).Update("finished_at", now).Error
			if sr.TechnicianID != nil {
				_ = h.assignment.ReleaseTechnician(*sr.TechnicianID)
			}
		}
	}

	// fresh()->load(['vehicle', 'service', 'technician'])
	fresh, ok := h.reload(r, sr.ID)
	if !ok {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}
	// Paridad: Laravel accede a $serviceRequest->user al notificar, así que la
	// relación queda cargada y el Resource la incluye solo en update.
	h.loadInto(r, fresh, "Vehicle", "Service", "Technician", "User")
	fresh.MarkLoaded("vehicle", "service", "technician", "user")

	httpx.JSON(w, http.StatusOK, map[string]any{
		"message": "Service request updated successfully",
		"request": serviceRequestResource(fresh),
	})
}

func (h *ServiceRequestHandler) Accept(w http.ResponseWriter, r *http.Request) {
	u := middleware.UserFromCtx(r)
	if u == nil {
		httpx.Unauthenticated(w)
		return
	}
	if u.Role != models.RoleTechnician {
		httpx.Error(w, http.StatusForbidden, "Only technicians can accept requests")
		return
	}

	sr, ok := h.findByParam(w, r)
	if !ok {
		return
	}

	// $technician = $user->technician — null → 422 'You are not available'
	techID := int64(0)
	var techUser int64
	if u.Technician != nil {
		var tech models.Technician
		if err := h.db.WithContext(r.Context()).First(&tech, u.Technician.ID).Error; err == nil {
			if !tech.Availability {
				httpx.Error(w, http.StatusUnprocessableEntity, "You are not available")
				return
			}
			techID = tech.ID
			techUser = tech.UserID
		} else {
			httpx.Error(w, http.StatusUnprocessableEntity, "You are not available")
			return
		}
	} else {
		httpx.Error(w, http.StatusUnprocessableEntity, "You are not available")
		return
	}

	// 422 outside the transaction (checks on the original model)
	if sr.Status != models.StatusPending {
		httpx.Error(w, http.StatusUnprocessableEntity, "Request is not available")
		return
	}
	if sr.TechnicianID != nil {
		httpx.Error(w, http.StatusUnprocessableEntity, "Request already has a technician assigned")
		return
	}

	// Transacción de paridad DB::transaction + lockForUpdate + revalidación interna
	errTx := h.db.WithContext(r.Context()).Transaction(func(tx *gorm.DB) error {
		var fresh models.ServiceRequest
		if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).
			First(&fresh, sr.ID).Error; err != nil {
			return err
		}
		if fresh.Status != models.StatusPending || fresh.TechnicianID != nil {
			return errGone{msg: "Request no longer available"}
		}
		if err := tx.Model(&models.ServiceRequest{}).Where("id = ?", sr.ID).Updates(map[string]any{
			"technician_id": techID,
			"status":        models.StatusAssigned,
		}).Error; err != nil {
			return err
		}
		return tx.Model(&models.Technician{}).Where("id = ?", techID).
			Update("availability", false).Error
	})
	if errTx != nil {
		var eg errGone
		if errors.Is(errTx, gorm.ErrRecordNotFound) {
			httpx.ModelNotFound(w, "ServiceRequest", sr.ID)
			return
		}
		if errors.As(errTx, &eg) {
			httpx.Error(w, http.StatusUnprocessableEntity, eg.msg)
			return
		}
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}

	fresh, ok := h.reload(r, sr.ID)
	if !ok {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}
	h.loadInto(r, fresh, "Vehicle", "Service", "Technician")
	fresh.MarkLoaded("vehicle", "service", "technician")

	// $technician->user->name ?? 'Técnico'
	name := "Técnico"
	var tu models.User
	if err := h.db.WithContext(r.Context()).First(&tu, techUser).Error; err == nil {
		name = tu.Name
	}
	h.notify.NotifyServiceRequestAssigned(r.Context(), fresh.UserID, fresh.ID, name)

	httpx.JSON(w, http.StatusOK, map[string]any{
		"message": "Request accepted successfully",
		"request": serviceRequestResource(fresh),
	})
}

func (h *ServiceRequestHandler) Destroy(w http.ResponseWriter, r *http.Request) {
	u := middleware.UserFromCtx(r)
	if u == nil {
		httpx.Unauthenticated(w)
		return
	}
	if u.Role != models.RoleAdmin {
		httpx.Error(w, http.StatusForbidden, "Unauthorized")
		return
	}

	sr, ok := h.findByParam(w, r)
	if !ok {
		return
	}
	if err := h.db.WithContext(r.Context()).Delete(sr).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}
	httpx.Message(w, http.StatusOK, "Service request deleted successfully")
}

// ---------- helpers ----------

type storeEvidenceRequest struct {
	Type     string  `json:"type"`
	FilePath string  `json:"file_path"`
	Notes    *string `json:"notes"`
}

// StoreEvidence — POST /api/requests/{id}/evidences (solo el técnico asignado).
//
// Registro fotográfico "before"/"after" del servicio. El frontend envía la imagen
// ya codificada en base64 (data URL) en `file_path`; para este entorno local no
// hay servidor de archivos, así que se guarda tal cual y se puede mostrar directo.
func (h *ServiceRequestHandler) StoreEvidence(w http.ResponseWriter, r *http.Request) {
	u := middleware.UserFromCtx(r)
	if u == nil {
		httpx.Unauthenticated(w)
		return
	}
	if u.Role != models.RoleTechnician || u.Technician == nil {
		httpx.Error(w, http.StatusForbidden, "Only technicians can upload evidences")
		return
	}

	sr, ok := h.findByParam(w, r)
	if !ok {
		return
	}
	if sr.TechnicianID == nil || *sr.TechnicianID != u.Technician.ID {
		httpx.Error(w, http.StatusForbidden, "Unauthorized")
		return
	}

	var in storeEvidenceRequest
	if err := decodeJSONLarge(r, &in); err != nil {
		httpx.Error(w, http.StatusUnprocessableEntity, "Datos inválidos")
		return
	}
	if in.Type != models.EvidenceBefore && in.Type != models.EvidenceAfter {
		httpx.ValidationErrorsOnly(w, map[string][]string{
			"type": {"El campo type debe ser before o after."},
		})
		return
	}
	if strings.TrimSpace(in.FilePath) == "" {
		httpx.ValidationErrorsOnly(w, map[string][]string{
			"file_path": {"El campo file_path es obligatorio."},
		})
		return
	}
	if err := validateEvidenceDataURL(in.FilePath); err != nil {
		httpx.ValidationErrorsOnly(w, map[string][]string{
			"file_path": {err.Error()},
		})
		return
	}

	ev := models.Evidence{
		ServiceRequestID: sr.ID,
		Type:             in.Type,
		FilePath:         in.FilePath,
		Notes:            in.Notes,
	}
	if err := h.db.WithContext(r.Context()).Create(&ev).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}

	httpx.JSON(w, http.StatusCreated, map[string]any{
		"message":  "Evidence created successfully",
		"evidence": dto.EvidenceResources([]models.Evidence{ev})[0],
	})
}

func (h *ServiceRequestHandler) findByParam(w http.ResponseWriter, r *http.Request) (*models.ServiceRequest, bool) {
	id, ok := requireID(w, r, "ServiceRequest")
	if !ok {
		return nil, false
	}
	var sr models.ServiceRequest
	if err := h.db.WithContext(r.Context()).First(&sr, id).Error; err != nil {
		if errors.Is(err, gorm.ErrRecordNotFound) {
			httpx.ModelNotFound(w, "ServiceRequest", id)
			return nil, false
		}
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return nil, false
	}
	return &sr, true
}

func (h *ServiceRequestHandler) reload(r *http.Request, id int64) (*models.ServiceRequest, bool) {
	var sr models.ServiceRequest
	if err := h.db.WithContext(r.Context()).First(&sr, id).Error; err != nil {
		return nil, false
	}
	return &sr, true
}

func (h *ServiceRequestHandler) loadInto(r *http.Request, sr *models.ServiceRequest, names ...string) {
	q := h.db.WithContext(r.Context())
	for _, n := range names {
		q = q.Preload(n)
	}
	_ = q.First(sr, sr.ID).Error
}

// errGone — condición de carrera dentro del lock (paridad abort(422)).
type errGone struct{ msg string }

func (e errGone) Error() string { return e.msg }

// validateEvidenceDataURL exige un data URL de imagen real y que el contenido
// decodificado coincida con el tipo declarado (JPEG/PNG/WebP), acotando el
// tamaño. Evita binarios disfrazados y cuerpos enormes (S9).
func validateEvidenceDataURL(raw string) error {
	const maxImageBytes = 5 << 20

	comma := strings.Index(raw, ",")
	if comma < 0 {
		return errors.New("file_path debe ser un data URL de imagen")
	}
	prefix := raw[:comma+1]
	payload := raw[comma+1:]

	if len(payload) > maxImageBytes*4/3+8 {
		return errors.New("la imagen supera el tamaño máximo permitido")
	}
	decoded, err := base64.StdEncoding.DecodeString(payload)
	if err != nil {
		return errors.New("base64 inválido")
	}
	if len(decoded) > maxImageBytes {
		return errors.New("la imagen supera el tamaño máximo permitido")
	}

	switch prefix {
	case "data:image/jpeg;base64,":
		if !bytes.HasPrefix(decoded, []byte{0xFF, 0xD8, 0xFF}) {
			return errors.New("el contenido no coincide con el tipo de imagen")
		}
		return nil
	case "data:image/png;base64,":
		if !bytes.HasPrefix(decoded, []byte{0x89, 'P', 'N', 'G', 0x0D, 0x0A, 0x1A, 0x0A}) {
			return errors.New("el contenido no coincide con el tipo de imagen")
		}
		return nil
	case "data:image/webp;base64,":
		if len(decoded) < 12 || string(decoded[0:4]) != "RIFF" || string(decoded[8:12]) != "WEBP" {
			return errors.New("el contenido no coincide con el tipo de imagen")
		}
		return nil
	default:
		return errors.New("formato de imagen no soportado (usa JPEG, PNG o WebP)")
	}
}
