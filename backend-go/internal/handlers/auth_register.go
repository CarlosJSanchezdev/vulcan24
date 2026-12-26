package handlers

import (
	"log/slog"
	"net/http"
	"strings"

	"gorm.io/gorm"

	"github.com/roadassist/backend/internal/auth"
	"github.com/roadassist/backend/internal/dto"
	"github.com/roadassist/backend/internal/httpx"
	"github.com/roadassist/backend/internal/middleware"
	"github.com/roadassist/backend/internal/models"
)

// Register — POST /api/auth/register
// Paridad Laravel: validación, transacción, auto-Technician si role=technician,
// 201 con {message, user, token, token_type, expires_in}.
func (h *AuthHandler) Register(w http.ResponseWriter, r *http.Request) {
	var req dto.RegisterRequest
	if err := decodeJSON(r, &req); err != nil {
		httpx.Error(w, http.StatusBadRequest, err.Error())
		return
	}
	if verr := h.validate.Struct(req); verr != nil {
		httpx.ValidationErrorsOnly(w, h.validationErrors(verr))
		return
	}

	email := normalizeEmail(req.Email)

	var count int64
	if err := h.db.WithContext(r.Context()).Model(&models.User{}).
		Where("email = ?", email).Count(&count).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}
	if count > 0 {
		httpx.ValidationErrorsOnly(w, map[string][]string{
			"email": {"El email ya ha sido registrado."},
		})
		return
	}

	hash, err := auth.Hash(req.Password, h.bcryptRounds)
	if err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}

	role := req.Role
	if role == "" {
		role = models.RoleClient
	}

	var phonePtr *string
	if strings.TrimSpace(req.Phone) != "" {
		title := req.Phone
		phonePtr = &title
	}

	var user models.User
	err = h.db.Transaction(func(tx *gorm.DB) error {
		user = models.User{
			Name:     req.Name,
			Email:    email,
			Password: hash,
			Phone:    phonePtr,
			Role:     role,
		}
		if err := tx.Create(&user).Error; err != nil {
			return err
		}
		if role == models.RoleTechnician {
			specialty := "Mecánica general"
			if err := tx.Create(&models.Technician{
				UserID:       user.ID,
				Specialty:    &specialty,
				Availability: false,
				Rating:       0,
			}).Error; err != nil {
				return err
			}
			if err := tx.Preload("Technician").First(&user, user.ID).Error; err != nil {
				return err
			}
		}
		return nil
	})
	if err != nil {
		// Carrera de dos registros: la unique key se castiga igual que el
		// pre-check (paridad del unique:users de Laravel → 422).
		slog.WarnContext(r.Context(), "registro fallido",
			slog.String("email", email), slog.String("error", err.Error()))
		httpx.ValidationErrorsOnly(w, map[string][]string{
			"email": {"El email ya ha sido registrado."},
		})
		return
	}

	payload, err := h.tokenResponse(user.ID, user.Role)
	if err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}

	// Cookie HttpOnly para el frontend web (S10); el JSON sigue sirviendo a nativo.
	setAuthCookie(w, r, payload.Token, h.jm.TTL())

	var userOut dto.RegisteredUserOut
	httpx.JSON(w, http.StatusCreated, map[string]any{
		"message":    "User registered successfully",
		"user":       userOut.FromUser(&user),
		"token":      payload.Token,
		"token_type": payload.TokenType,
		"expires_in": payload.ExpiresIn,
	})
}

// Login — POST /api/auth/login
// Paridad Laravel: email normalizado, 401 {error: Invalid credentials},
// traza de fallo con email+IP (nunca password), 200 {token,...}.
func (h *AuthHandler) Login(w http.ResponseWriter, r *http.Request) {
	var req dto.LoginRequest
	if err := decodeJSON(r, &req); err != nil {
		httpx.Error(w, http.StatusBadRequest, err.Error())
		return
	}
	if verr := h.validate.Struct(req); verr != nil {
		httpx.ValidationErrorsOnly(w, h.validationErrors(verr))
		return
	}

	email := normalizeEmail(req.Email)

	var user models.User
	err := h.db.WithContext(r.Context()).Where("email = ?", email).First(&user).Error
	if err != nil || !auth.Verify(user.Password, req.Password) {
		// Traza de auditoría paridad Log::warning de Laravel; sin password.
		slog.WarnContext(r.Context(), "intento de login fallido",
			slog.String("email", email), slog.String("ip", r.RemoteAddr))
		httpx.Error(w, http.StatusUnauthorized, "Invalid credentials")
		return
	}

	payload, err := h.tokenResponse(user.ID, user.Role)
	if err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}

	// Cookie HttpOnly para el frontend web (S10); el JSON sigue sirviendo a nativo.
	setAuthCookie(w, r, payload.Token, h.jm.TTL())
	httpx.JSON(w, http.StatusOK, payload)
}

// Me — GET /api/auth/me
// Paridad Laravel: el usuario viene del middleware (DB, no claim), con la
// relación technician cargada (AuthController@me usa $user->load('technician')).
func (h *AuthHandler) Me(w http.ResponseWriter, r *http.Request) {
	user := middleware.UserFromCtx(r)
	if user == nil {
		httpx.Unauthenticated(w)
		return
	}
	var out dto.UserOut
	httpx.JSON(w, http.StatusOK, out.FromUser(user))
}

// Logout — POST /api/auth/logout
// Paridad JWTAuth::invalidate: agrega el jti a la denylist hasta expiración.
func (h *AuthHandler) Logout(jm *auth.Manager) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		claims, err := jm.Parse(middleware.TokenFromCtx(r))
		if err == nil && claims.ID != "" && claims.ExpiresAt != nil {
			jm.Deny(claims.ID, claims.ExpiresAt.Time)
		}
		clearAuthCookie(w, r)
		httpx.Message(w, http.StatusOK, "Successfully logged out")
	}
}

// Refresh — POST /api/auth/refresh
// Paridad JWTAuth::refresh: emite un token nuevo para el mismo usuario.
// El rol se re-lee de la DB (usarlo del claim sería stale tras cambio de rol).
func (h *AuthHandler) Refresh(jm *auth.Manager) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		user := middleware.UserFromCtx(r)
		if user == nil {
			httpx.Unauthenticated(w)
			return
		}
		payload, err := h.tokenResponse(user.ID, user.Role)
		if err != nil {
			httpx.Error(w, http.StatusInternalServerError, "Error interno")
			return
		}
		setAuthCookie(w, r, payload.Token, jm.TTL())
		httpx.JSON(w, http.StatusOK, payload)
	}
}

// ForgotPassword — POST /api/auth/forgot-password
// Responde SIEMPRE el mismo 200 (exista o no la cuenta) para no revelar qué
// emails están registrados (S6 del informe de seguridad). Todavía no envía
// correo real: la respuesta es genérica a propósito.
func (h *AuthHandler) ForgotPassword(w http.ResponseWriter, r *http.Request) {
	var req dto.ForgotPasswordRequest
	if err := decodeJSON(r, &req); err != nil {
		httpx.Error(w, http.StatusBadRequest, err.Error())
		return
	}
	if verr := h.validate.Struct(req); verr != nil {
		httpx.ValidationErrorsOnly(w, h.validationErrors(verr))
		return
	}

	// Solo se consulta para dejar traza; la respuesta no depende del resultado.
	email := normalizeEmail(req.Email)
	var count int64
	if err := h.db.WithContext(r.Context()).Model(&models.User{}).
		Where("email = ?", email).Count(&count).Error; err == nil && count > 0 {
		// Aquí iría el envío del correo/token. Hoy no existe.
	}

	httpx.Message(w, http.StatusOK,
		"Si el correo está registrado, recibirás un enlace para restablecer tu contraseña.")
}
