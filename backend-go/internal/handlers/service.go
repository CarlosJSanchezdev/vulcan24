package handlers

import (
	"net/http"
	"strings"

	"gorm.io/gorm"

	"github.com/roadassist/backend/internal/dto"
	"github.com/roadassist/backend/internal/httpx"
	"github.com/roadassist/backend/internal/middleware"
	"github.com/roadassist/backend/internal/models"
)

type ServiceHandler struct {
	db *gorm.DB
}

func NewServiceHandler(db *gorm.DB) *ServiceHandler {
	return &ServiceHandler{db: db}
}

// Index — GET /api/services. Admin ve todas; el resto solo is_active=true.
func (h *ServiceHandler) Index(w http.ResponseWriter, r *http.Request) {
	user := middleware.UserFromCtx(r)

	q := h.db.WithContext(r.Context()).Model(&models.Service{})
	if user != nil && user.IsAdmin() {
		// Paridad: el admin ve TODAS (incluyendo inactivas), sin filtro.
	} else {
		q = q.Where("is_active = ?", true)
	}

	var services []models.Service
	if err := q.Order("id ASC").Find(&services).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}
	// Laravel: ServiceResource::collection → {"data":[...]}.
	httpx.JSON(w, http.StatusOK, map[string]any{"data": dto.ServiceResources(services)})
}

func (h *ServiceHandler) loadAdmin(w http.ResponseWriter, r *http.Request, pathID string) *models.Service {
	user := middleware.UserFromCtx(r)
	if user == nil || !user.IsAdmin() {
		httpx.Error(w, http.StatusForbidden, "Unauthorized")
		return nil
	}
	return h.load(w, r, pathID)
}

func (h *ServiceHandler) load(w http.ResponseWriter, r *http.Request, pathID string) *models.Service {
	id, err := idOf(pathID)
	if err != nil {
		httpx.ModelNotFound(w, "Service", pathID)
		return nil
	}
	var s models.Service
	if err := h.db.WithContext(r.Context()).First(&s, id).Error; err != nil {
		httpx.ModelNotFound(w, "Service", id)
		return nil
	}
	return &s
}

func (h *ServiceHandler) validate(name string, description string, basePrice float64, durationMinutes int, isActive *bool, creating bool) map[string][]string {
	errs := map[string][]string{}
	add := func(f, m string) { errs[f] = append(errs[f], m) }

	if creating {
		if strings.TrimSpace(name) == "" {
			add("name", "El campo name es obligatorio.")
		}
		if basePrice <= 0 && !isZero(basePrice) {
			add("base_price", "El campo base_price es obligatorio.")
		}
	}
	if len(name) > 255 {
		add("name", "El campo name no puede exceder 255 caracteres.")
	}
	if basePrice < 0 {
		add("base_price", "El campo base_price no puede ser negativo.")
	}
	if durationMinutes < 1 {
		add("duration_minutes", "El campo duration_minutes debe ser al menos 1.")
	}
	if len(errs) == 0 {
		return nil
	}
	return errs
}

func isZero(v float64) bool { return v == 0 }

// Store — POST /api/services (admin).
func (h *ServiceHandler) Store(w http.ResponseWriter, r *http.Request) {
	user := middleware.UserFromCtx(r)
	if user == nil || !user.IsAdmin() {
		httpx.Error(w, http.StatusForbidden, "Unauthorized")
		return
	}

	var in dto.ServiceStoreRequest
	if err := decodeJSON(r, &in); err != nil {
		httpx.Error(w, http.StatusBadRequest, err.Error())
		return
	}

	duration := 30
	if in.DurationMinutes != nil {
		duration = *in.DurationMinutes
	}
	isActive := true
	if in.IsActive != nil {
		isActive = *in.IsActive
	}

	desc := in.Description
	if strings.TrimSpace(desc) == "" {
		desc = ""
	}

	s := &models.Service{
		Name:            in.Name,
		Description:     ptrString(desc),
		BasePrice:       in.BasePrice,
		DurationMinutes: duration,
		IsActive:        isActive,
	}
	if errs := h.validate(in.Name, in.Description, in.BasePrice, duration, in.IsActive, true); errs != nil {
		httpx.ValidationErrors(w, errs)
		return
	}

	if err := h.db.WithContext(r.Context()).Create(s).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}
	httpx.JSON(w, http.StatusCreated, map[string]any{
		"message": "Service created successfully",
		"service": dto.ServiceResource(s),
	})
}

func (h *ServiceHandler) Show(w http.ResponseWriter, r *http.Request) {
	// Paridad ServiceController@show: sin role check (solo auth del grupo).
	s := h.load(w, r, chiParam(r, "service"))
	if s == nil {
		return
	}
	httpx.JSON(w, http.StatusOK, dto.ServiceResource(s))
}

func (h *ServiceHandler) Update(w http.ResponseWriter, r *http.Request) {
	s := h.loadAdmin(w, r, chiParam(r, "service"))
	if s == nil {
		return
	}

	var in dto.ServiceUpdateRequest
	if err := decodeJSON(r, &in); err != nil {
		httpx.Error(w, http.StatusBadRequest, err.Error())
		return
	}

	if in.Name != nil {
		s.Name = *in.Name
	}
	if in.Description != nil {
		s.Description = ptrString(*in.Description)
	}
	if in.BasePrice != nil {
		s.BasePrice = *in.BasePrice
	}
	if in.DurationMinutes != nil {
		s.DurationMinutes = *in.DurationMinutes
	}
	if in.IsActive != nil {
		s.IsActive = *in.IsActive
	}

	if errs := h.validate(s.Name, "", s.BasePrice, s.DurationMinutes, nil, false); errs != nil {
		httpx.ValidationErrors(w, errs)
		return
	}

	if err := h.db.WithContext(r.Context()).Save(s).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}
	httpx.JSON(w, http.StatusOK, map[string]any{
		"message": "Service updated successfully",
		"service": dto.ServiceResource(s),
	})
}

func (h *ServiceHandler) Destroy(w http.ResponseWriter, r *http.Request) {
	s := h.loadAdmin(w, r, chiParam(r, "service"))
	if s == nil {
		return
	}
	if err := h.db.WithContext(r.Context()).Delete(s).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}
	httpx.Message(w, http.StatusOK, "Service deleted successfully")
}

func ptrString(s string) *string {
	if s == "" {
		return nil
	}
	return &s
}
