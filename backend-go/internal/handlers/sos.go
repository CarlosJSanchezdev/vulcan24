package handlers

import (
	"errors"
	"net/http"
	"time"

	"gorm.io/gorm"

	"github.com/roadassist/backend/internal/dto"
	"github.com/roadassist/backend/internal/httpx"
	"github.com/roadassist/backend/internal/middleware"
	"github.com/roadassist/backend/internal/models"
)

// SOSHandler — Moto SOS (F6).
//
// Activar un SOS registra una alerta con la posición GPS del usuario y devuelve
// sus contactos de emergencia para que el dispositivo les envíe el aviso
// (WhatsApp/SMS con coordenadas). Solo puede haber una alerta activa por
// usuario: crear una nueva resuelve las anteriores. El dueño puede finalizarla
// con POST /api/sos/{id}/resolve.
type SOSHandler struct {
	db *gorm.DB
}

func NewSOSHandler(db *gorm.DB) *SOSHandler {
	return &SOSHandler{db: db}
}

func sosOut(a *models.SOSAlert) dto.SOSAlertOut {
	out := dto.SOSAlertOut{
		ID:        a.ID,
		VehicleID: a.VehicleID,
		Latitude:  a.Latitude,
		Longitude: a.Longitude,
		Message:   a.Message,
		Status:    a.Status,
		CreatedAt: dto.ISO(a.CreatedAt),
	}
	if a.ResolvedAt != nil {
		s := dto.ISO(*a.ResolvedAt)
		out.ResolvedAt = &s
	}
	return out
}

func (h *SOSHandler) userContacts(r *http.Request, userID int64) ([]dto.EmergencyContactOut, error) {
	var contacts []models.EmergencyContact
	if err := h.db.WithContext(r.Context()).
		Where("user_id = ?", userID).Order("id ASC").Find(&contacts).Error; err != nil {
		return nil, err
	}
	return contactsOut(contacts), nil
}

// Create — POST /api/sos
func (h *SOSHandler) Create(w http.ResponseWriter, r *http.Request) {
	user := middleware.UserFromCtx(r)
	if user == nil {
		httpx.Unauthenticated(w)
		return
	}
	var in dto.SOSCreateRequest
	if err := decodeJSON(r, &in); err != nil {
		httpx.Error(w, http.StatusBadRequest, err.Error())
		return
	}

	errs := map[string][]string{}
	add := func(f, m string) { errs[f] = append(errs[f], m) }

	switch {
	case in.Latitude == nil:
		add("latitude", "El campo latitude es obligatorio.")
	case *in.Latitude < -90 || *in.Latitude > 90:
		add("latitude", "El campo latitude debe estar entre -90 y 90.")
	}
	switch {
	case in.Longitude == nil:
		add("longitude", "El campo longitude es obligatorio.")
	case *in.Longitude < -180 || *in.Longitude > 180:
		add("longitude", "El campo longitude debe estar entre -180 y 180.")
	}
	if in.Message != nil && len([]rune(*in.Message)) > 255 {
		add("message", "El campo message no puede exceder 255 caracteres.")
	}
	var vehicleID *int64
	if in.VehicleID != nil && *in.VehicleID != 0 {
		var owned int64
		if err := h.db.WithContext(r.Context()).Model(&models.Vehicle{}).
			Where("id = ? AND user_id = ?", *in.VehicleID, user.ID).
			Count(&owned).Error; err != nil {
			httpx.Error(w, http.StatusInternalServerError, "Error interno")
			return
		}
		if owned == 0 {
			add("vehicle_id", "El vehículo seleccionado no es válido.")
		} else {
			vehicleID = in.VehicleID
		}
	}
	if len(errs) > 0 {
		httpx.ValidationErrors(w, errs)
		return
	}

	now := time.Now().UTC()
	err := h.db.WithContext(r.Context()).Transaction(func(tx *gorm.DB) error {
		// Una sola alerta activa por usuario.
		if err := tx.Model(&models.SOSAlert{}).
			Where("user_id = ? AND status = ?", user.ID, models.SOSStatusActive).
			Updates(map[string]any{
				"status":      models.SOSStatusResolved,
				"resolved_at": now,
			}).Error; err != nil {
			return err
		}
		alert := models.SOSAlert{
			UserID:    user.ID,
			VehicleID: vehicleID,
			Latitude:  *in.Latitude,
			Longitude: *in.Longitude,
			Message:   in.Message,
			Status:    models.SOSStatusActive,
		}
		return tx.Create(&alert).Error
	})
	if err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}

	var alert models.SOSAlert
	if err := h.db.WithContext(r.Context()).
		Where("user_id = ? AND status = ?", user.ID, models.SOSStatusActive).
		Order("id DESC").First(&alert).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}
	contacts, err := h.userContacts(r, user.ID)
	if err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}
	httpx.JSON(w, http.StatusCreated, map[string]any{
		"message":  "Moto SOS activado",
		"alert":    sosOut(&alert),
		"contacts": contacts,
	})
}

// Active — GET /api/sos/active
func (h *SOSHandler) Active(w http.ResponseWriter, r *http.Request) {
	user := middleware.UserFromCtx(r)
	if user == nil {
		httpx.Unauthenticated(w)
		return
	}
	var alert models.SOSAlert
	err := h.db.WithContext(r.Context()).
		Where("user_id = ? AND status = ?", user.ID, models.SOSStatusActive).
		Order("id DESC").First(&alert).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		contacts, cerr := h.userContacts(r, user.ID)
		if cerr != nil {
			httpx.Error(w, http.StatusInternalServerError, "Error interno")
			return
		}
		httpx.JSON(w, http.StatusOK, map[string]any{"alert": nil, "contacts": contacts})
		return
	}
	if err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}
	contacts, cerr := h.userContacts(r, user.ID)
	if cerr != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}
	httpx.JSON(w, http.StatusOK, map[string]any{
		"alert":    sosOut(&alert),
		"contacts": contacts,
	})
}

// Resolve — POST /api/sos/{id}/resolve
func (h *SOSHandler) Resolve(w http.ResponseWriter, r *http.Request) {
	user := middleware.UserFromCtx(r)
	if user == nil {
		httpx.Unauthenticated(w)
		return
	}
	raw := chiParam(r, "id")
	id, err := idOf(raw)
	if err != nil {
		httpx.ModelNotFound(w, "SOSAlert", raw)
		return
	}
	var alert models.SOSAlert
	if err := h.db.WithContext(r.Context()).First(&alert, id).Error; err != nil {
		if errors.Is(err, gorm.ErrRecordNotFound) {
			httpx.ModelNotFound(w, "SOSAlert", id)
			return
		}
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}
	if alert.UserID != user.ID {
		httpx.Error(w, http.StatusForbidden, "Unauthorized")
		return
	}
	if alert.Status == models.SOSStatusActive {
		now := time.Now().UTC()
		if err := h.db.WithContext(r.Context()).Model(&alert).
			Updates(map[string]any{
				"status":      models.SOSStatusResolved,
				"resolved_at": now,
			}).Error; err != nil {
			httpx.Error(w, http.StatusInternalServerError, "Error interno")
			return
		}
		alert.Status = models.SOSStatusResolved
		alert.ResolvedAt = &now
	}
	httpx.JSON(w, http.StatusOK, map[string]any{
		"message": "Moto SOS finalizado",
		"alert":   sosOut(&alert),
	})
}
