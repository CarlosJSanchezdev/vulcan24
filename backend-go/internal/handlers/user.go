package handlers

import (
	"errors"
	"log/slog"
	"net/http"
	"strconv"
	"time"

	"gorm.io/gorm"

	"github.com/roadassist/backend/internal/dto"
	"github.com/roadassist/backend/internal/httpx"
	"github.com/roadassist/backend/internal/middleware"
	"github.com/roadassist/backend/internal/models"
)

// UserHandler — paridad de UserController (index/updateRole, grupo admin).
type UserHandler struct {
	db *gorm.DB
}

func NewUserHandler(db *gorm.DB) *UserHandler {
	return &UserHandler{db: db}
}

// userOut — shape del map() Laravel de UserController.
func userOut(usr *models.User) map[string]any {
	var techID any // technician?->id
	if usr.Technician != nil {
		techID = usr.Technician.ID
	}
	return map[string]any{
		"id":            usr.ID,
		"name":          usr.Name,
		"email":         usr.Email,
		"phone":         usr.Phone,
		"role":          usr.Role,
		"technician_id": techID,
		"created_at":    dto.ISO(usr.CreatedAt),
	}
}

// Index — GET /users (admin): todos con technician.
func (h *UserHandler) Index(w http.ResponseWriter, r *http.Request) {
	var users []models.User
	if err := h.db.WithContext(r.Context()).
		Preload("Technician").
		Order("id ASC").Find(&users).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}
	out := make([]map[string]any, 0, len(users))
	for i := range users {
		out = append(out, userOut(&users[i]))
	}
	httpx.JSON(w, http.StatusOK, map[string]any{"data": out})
}

// UpdateRole — PUT /users/{user}/role con guard del último admin.
func (h *UserHandler) UpdateRole(w http.ResponseWriter, r *http.Request) {
	current := middleware.UserFromCtx(r)
	if current == nil {
		httpx.Unauthenticated(w)
		return
	}

	rawID := chiParam(r, "id")
	id, err := strconv.ParseInt(rawID, 10, 64)
	if err != nil {
		httpx.ModelNotFound(w, "User", rawID)
		return
	}

	var target models.User
	if err := h.db.WithContext(r.Context()).First(&target, id).Error; err != nil {
		if errors.Is(err, gorm.ErrRecordNotFound) {
			httpx.ModelNotFound(w, "User", id)
			return
		}
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}

	body := map[string]any{}
	if err := decodeLooseJSON(r, &body); err != nil {
		httpx.Error(w, http.StatusUnprocessableEntity, "Datos inválidos")
		return
	}
	newRole, ok := body["role"].(string)
	if !ok || newRole == "" {
		httpx.ValidationErrors(w, httpx.SingleError("role", "El campo rol es obligatorio."))
		return
	}
	switch newRole {
	case models.RoleClient, models.RoleTechnician, models.RoleServiceCenter, models.RoleAdmin:
	default:
		httpx.ValidationErrors(w, httpx.SingleError("role",
			"El campo rol seleccionado no es válido."))
		return
	}

	// Guard: solo se entra si el remitente es el propio admin degradándose
	// (paridad $isSelfUpdate && $isRemovingAdmin && count<=1 → 403).
	isSelfRemovingAdmin := current.Role == models.RoleAdmin &&
		current.ID == target.ID && newRole != models.RoleAdmin
	if isSelfRemovingAdmin {
		var adminCount int64
		h.db.WithContext(r.Context()).Model(&models.User{}).
			Where("role = ?", models.RoleAdmin).Count(&adminCount)
		if adminCount <= 1 {
			httpx.Error(w, http.StatusForbidden,
				"No puedes degradar al último administrador. Crea otro admin primero.")
			return
		}
	}

	// Audit log (paridad Log::info('Role change', ...))
	slog.Info("Role change",
		"changed_by", current.ID,
		"changed_user", target.ID,
		"old_role", target.Role,
		"new_role", newRole,
		"ts", time.Now().UTC().Format(time.RFC3339))

	// $user->technician()->create(...) si el perfil no existe aún
	var tech models.Technician
	err = h.db.WithContext(r.Context()).
		Where("user_id = ?", target.ID).First(&tech).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		if err := h.db.WithContext(r.Context()).Create(&models.Technician{
			UserID:       target.ID,
			Availability: false,
			Rating:       0,
		}).Error; err != nil {
			httpx.Error(w, http.StatusInternalServerError, "Error interno")
			return
		}
	}

	if err := h.db.WithContext(r.Context()).Model(&target).
		Update("role", newRole).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}
	var fresh models.User
	if err := h.db.WithContext(r.Context()).Preload("Technician").
		First(&fresh, target.ID).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}

	httpx.JSON(w, http.StatusOK, map[string]any{
		"message": "Role updated successfully",
		"user":    userOut(&fresh),
	})
}
