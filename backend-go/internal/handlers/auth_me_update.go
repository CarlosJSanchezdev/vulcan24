package handlers

import (
	"net/http"
	"strings"
	"time"

	"github.com/roadassist/backend/internal/auth"
	"github.com/roadassist/backend/internal/dto"
	"github.com/roadassist/backend/internal/httpx"
	"github.com/roadassist/backend/internal/middleware"
	"github.com/roadassist/backend/internal/models"
)

// UpdateMe — PUT/PATCH /api/auth/me (F6: perfil editable).
//
// Edita el nombre, el teléfono y la moto principal del usuario autenticado, y
// opcionalmente la contraseña. El correo NO se cambia aquí: es el identificador
// de la cuenta. Cambiar la contraseña exige `current_password` verificado con
// bcrypt. Cualquier intento de asignar como principal un vehículo ajeno se
// rechaza con 422.
func (h *AuthHandler) UpdateMe(w http.ResponseWriter, r *http.Request) {
	user := middleware.UserFromCtx(r)
	if user == nil {
		httpx.Unauthenticated(w)
		return
	}

	var in dto.UpdateProfileRequest
	if err := decodeJSON(r, &in); err != nil {
		httpx.Error(w, http.StatusBadRequest, err.Error())
		return
	}

	errs := map[string][]string{}
	add := func(f, m string) { errs[f] = append(errs[f], m) }

	updates := map[string]any{}

	if in.Name != nil {
		name := strings.TrimSpace(*in.Name)
		switch {
		case name == "":
			add("name", "El campo name es obligatorio.")
		case len([]rune(name)) > 255:
			add("name", "El campo name no puede exceder 255 caracteres.")
		default:
			updates["name"] = name
		}
	}

	if in.Phone != nil {
		phone := strings.TrimSpace(*in.Phone)
		switch {
		case len([]rune(phone)) > 20:
			add("phone", "El campo phone no puede exceder 20 caracteres.")
		case phone == "":
			updates["phone"] = nil
		default:
			updates["phone"] = phone
		}
	}

	if in.Password != nil {
		switch {
		case len(*in.Password) < 6:
			add("password", "El campo password debe tener al menos 6 caracteres.")
		case in.CurrentPassword == nil || *in.CurrentPassword == "":
			add("current_password", "El campo current_password es obligatorio.")
		case !auth.Verify(user.Password, *in.CurrentPassword):
			add("current_password", "La contraseña actual no es correcta.")
		default:
			hash, err := auth.Hash(*in.Password, h.bcryptRounds)
			if err != nil {
				httpx.Error(w, http.StatusInternalServerError, "Error interno")
				return
			}
			updates["password"] = hash
		}
	}

	if in.PrimaryVehicleID != nil {
		if *in.PrimaryVehicleID == 0 {
			updates["primary_vehicle_id"] = nil
		} else {
			var owned int64
			if err := h.db.WithContext(r.Context()).Model(&models.Vehicle{}).
				Where("id = ? AND user_id = ?", *in.PrimaryVehicleID, user.ID).
				Count(&owned).Error; err != nil {
				httpx.Error(w, http.StatusInternalServerError, "Error interno")
				return
			}
			if owned == 0 {
				add("primary_vehicle_id", "El vehículo seleccionado no es válido.")
			} else {
				updates["primary_vehicle_id"] = *in.PrimaryVehicleID
			}
		}
	}

	if len(errs) > 0 {
		httpx.ValidationErrors(w, errs)
		return
	}

	if len(updates) > 0 {
		updates["updated_at"] = time.Now().UTC()
		if err := h.db.WithContext(r.Context()).Model(&models.User{}).
			Where("id = ?", user.ID).Updates(updates).Error; err != nil {
			httpx.Error(w, http.StatusInternalServerError, "Error interno")
			return
		}
	}

	var fresh models.User
	if err := h.db.WithContext(r.Context()).Preload("Technician").
		First(&fresh, user.ID).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}

	var out dto.UserOut
	httpx.JSON(w, http.StatusOK, map[string]any{
		"message": "Profile updated successfully",
		"user":    out.FromUser(&fresh),
	})
}
