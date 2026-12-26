package handlers

import (
	"errors"
	"net/http"
	"strings"

	"gorm.io/gorm"

	"github.com/roadassist/backend/internal/dto"
	"github.com/roadassist/backend/internal/httpx"
	"github.com/roadassist/backend/internal/middleware"
	"github.com/roadassist/backend/internal/models"
)

// maxEmergencyContacts — límite por usuario (el diseño muestra 2, se permite
// hasta 5 para no quedar corto sin abrir un vector de spam).
const maxEmergencyContacts = 5

// EmergencyContactHandler — CRUD de contactos de emergencia (F6, Moto SOS).
// Cada usuario solo ve y modifica los suyos.
type EmergencyContactHandler struct {
	db *gorm.DB
}

func NewEmergencyContactHandler(db *gorm.DB) *EmergencyContactHandler {
	return &EmergencyContactHandler{db: db}
}

func contactOut(c *models.EmergencyContact) dto.EmergencyContactOut {
	return dto.EmergencyContactOut{
		ID:           c.ID,
		Name:         c.Name,
		Phone:        c.Phone,
		Relationship: c.Relationship,
		CreatedAt:    dto.ISO(c.CreatedAt),
	}
}

func contactsOut(cs []models.EmergencyContact) []dto.EmergencyContactOut {
	out := make([]dto.EmergencyContactOut, 0, len(cs))
	for i := range cs {
		out = append(out, contactOut(&cs[i]))
	}
	return out
}

func validateContact(in dto.EmergencyContactRequest) map[string][]string {
	errs := map[string][]string{}
	add := func(f, m string) { errs[f] = append(errs[f], m) }

	name := strings.TrimSpace(in.Name)
	phone := strings.TrimSpace(in.Phone)
	switch {
	case name == "":
		add("name", "El campo name es obligatorio.")
	case len([]rune(name)) > 100:
		add("name", "El campo name no puede exceder 100 caracteres.")
	}
	switch {
	case phone == "":
		add("phone", "El campo phone es obligatorio.")
	case len(phone) < 7 || len(phone) > 20:
		add("phone", "El campo phone debe tener entre 7 y 20 caracteres.")
	}
	if in.Relationship != nil && len([]rune(*in.Relationship)) > 50 {
		add("relationship", "El campo relationship no puede exceder 50 caracteres.")
	}
	if len(errs) == 0 {
		return nil
	}
	return errs
}

// loadOwned — 404 si no existe; 403 si es de otro usuario.
func (h *EmergencyContactHandler) loadOwned(w http.ResponseWriter, r *http.Request, pathID string, userID int64) *models.EmergencyContact {
	id, err := idOf(pathID)
	if err != nil {
		httpx.ModelNotFound(w, "EmergencyContact", pathID)
		return nil
	}
	var c models.EmergencyContact
	if err := h.db.WithContext(r.Context()).First(&c, id).Error; err != nil {
		if errors.Is(err, gorm.ErrRecordNotFound) {
			httpx.ModelNotFound(w, "EmergencyContact", id)
			return nil
		}
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return nil
	}
	if c.UserID != userID {
		httpx.Error(w, http.StatusForbidden, "Unauthorized")
		return nil
	}
	return &c
}

// Index — GET /api/emergency-contacts
func (h *EmergencyContactHandler) Index(w http.ResponseWriter, r *http.Request) {
	user := middleware.UserFromCtx(r)
	if user == nil {
		httpx.Unauthenticated(w)
		return
	}
	var contacts []models.EmergencyContact
	if err := h.db.WithContext(r.Context()).
		Where("user_id = ?", user.ID).Order("id ASC").
		Find(&contacts).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}
	httpx.JSON(w, http.StatusOK, map[string]any{"data": contactsOut(contacts)})
}

// Store — POST /api/emergency-contacts (máx. 5 por usuario)
func (h *EmergencyContactHandler) Store(w http.ResponseWriter, r *http.Request) {
	user := middleware.UserFromCtx(r)
	if user == nil {
		httpx.Unauthenticated(w)
		return
	}
	var in dto.EmergencyContactRequest
	if err := decodeJSON(r, &in); err != nil {
		httpx.Error(w, http.StatusBadRequest, err.Error())
		return
	}
	if errs := validateContact(in); errs != nil {
		httpx.ValidationErrors(w, errs)
		return
	}

	var count int64
	if err := h.db.WithContext(r.Context()).Model(&models.EmergencyContact{}).
		Where("user_id = ?", user.ID).Count(&count).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}
	if count >= maxEmergencyContacts {
		httpx.ValidationErrors(w, httpx.SingleError("contacts",
			"Solo puedes registrar hasta 5 contactos de emergencia."))
		return
	}

	c := models.EmergencyContact{
		UserID:       user.ID,
		Name:         strings.TrimSpace(in.Name),
		Phone:        strings.TrimSpace(in.Phone),
		Relationship: in.Relationship,
	}
	if err := h.db.WithContext(r.Context()).Create(&c).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}
	httpx.JSON(w, http.StatusCreated, map[string]any{
		"message": "Emergency contact created successfully",
		"contact": contactOut(&c),
	})
}

// Update — PUT/PATCH /api/emergency-contacts/{id}
func (h *EmergencyContactHandler) Update(w http.ResponseWriter, r *http.Request) {
	user := middleware.UserFromCtx(r)
	if user == nil {
		httpx.Unauthenticated(w)
		return
	}
	c := h.loadOwned(w, r, chiParam(r, "id"), user.ID)
	if c == nil {
		return
	}
	var in dto.EmergencyContactRequest
	if err := decodeJSON(r, &in); err != nil {
		httpx.Error(w, http.StatusBadRequest, err.Error())
		return
	}
	if errs := validateContact(in); errs != nil {
		httpx.ValidationErrors(w, errs)
		return
	}
	c.Name = strings.TrimSpace(in.Name)
	c.Phone = strings.TrimSpace(in.Phone)
	c.Relationship = in.Relationship
	if err := h.db.WithContext(r.Context()).Save(c).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}
	httpx.JSON(w, http.StatusOK, map[string]any{
		"message": "Emergency contact updated successfully",
		"contact": contactOut(c),
	})
}

// Destroy — DELETE /api/emergency-contacts/{id}
func (h *EmergencyContactHandler) Destroy(w http.ResponseWriter, r *http.Request) {
	user := middleware.UserFromCtx(r)
	if user == nil {
		httpx.Unauthenticated(w)
		return
	}
	c := h.loadOwned(w, r, chiParam(r, "id"), user.ID)
	if c == nil {
		return
	}
	if err := h.db.WithContext(r.Context()).Delete(c).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}
	httpx.Message(w, http.StatusOK, "Emergency contact deleted successfully")
}
