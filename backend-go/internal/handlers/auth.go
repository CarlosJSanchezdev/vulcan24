package handlers

import (
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"strings"

	"github.com/go-playground/validator/v10"
	"gorm.io/gorm"

	"github.com/roadassist/backend/internal/auth"
	"github.com/roadassist/backend/internal/httpx"
	"github.com/roadassist/backend/internal/middleware"
	"github.com/roadassist/backend/internal/models"
)

// AuthHandler — paridad con AuthController de Laravel:
//   - Login normaliza email (trim + lower): los teclados de móvil capitalizan
//     y Postgres compara case-sensitive (bug histórico documentado).
//   - Registro auto-crea Technician cuando role=technician, en transacción.
//   - 401 {"error": "Invalid credentials"}; fallos de login se logs sin password.

type AuthHandler struct {
	db           *gorm.DB
	jm           *auth.Manager
	bcryptRounds int
	validate     *validator.Validate
}

func NewAuthHandler(db *gorm.DB, jm *auth.Manager, bcryptRounds int) *AuthHandler {
	return &AuthHandler{
		db:           db,
		jm:           jm,
		bcryptRounds: bcryptRounds,
		validate:     validator.New(),
	}
}

// normalizeEmail — paridad con mb_strtolower(trim(...)) de AuthController.
// Se aplica en register y en login para que lo almacenado y lo buscado usen el
// mismo formato.
func normalizeEmail(raw string) string {
	return strings.ToLower(strings.TrimSpace(raw))
}

func (h *AuthHandler) validationErrors(err error) map[string][]string {
	out := map[string][]string{}
	for _, ve := range err.(validator.ValidationErrors) {
		field := strings.ToLower(ve.Field())
		// Paridad regla `confirmed` de Laravel: el error se reporta bajo
		// `password`, no bajo `password_confirmation`, y con mensaje propio.
		if field == "passwordconfirmation" {
			out["password"] = append(out["password"], "La confirmación de contraseña no coincide.")
			continue
		}
		switch ve.Tag() {
		case "required":
			out[field] = append(out[field], "El campo "+field+" es obligatorio.")
		case "email":
			out[field] = append(out[field], "El "+field+" debe ser una dirección de correo válida.")
		case "min":
			out[field] = append(out[field], "El "+field+" debe tener al menos "+ve.Param()+" caracteres.")
		case "max":
			out[field] = append(out[field], "El "+field+" no puede exceder "+ve.Param()+" caracteres.")
		case "oneof":
			out[field] = append(out[field], "El valor seleccionado es inválido.")
		case "eqfield":
			out[field] = append(out[field], "La confirmación de contraseña no coincide.")
		default:
			out[field] = append(out[field], "El campo es inválido.")
		}
	}
	return out
}

// tokenPayload — respuesta unificada login/refresh/register.
// Paridad: {token, token_type: "bearer", expires_in} donde expires_in en segundos.
type tokenPayload struct {
	Token     string `json:"token"`
	TokenType string `json:"token_type"`
	ExpiresIn int64  `json:"expires_in"`
}

func (h *AuthHandler) tokenResponse(userID int64, role string) (*tokenPayload, error) {
	token, _, err := h.jm.Issue(userID, role)
	if err != nil {
		return nil, err
	}
	return &tokenPayload{
		Token:     token,
		TokenType: "bearer",
		ExpiresIn: int64(h.jm.TTL().Seconds()),
	}, nil
}

func decodeJSON(r *http.Request, v any) error {
	if r.Body == nil {
		return errors.New("cuerpo vacío")
	}
	defer r.Body.Close()

	dec := json.NewDecoder(http.MaxBytesReader(nil, r.Body, 1<<20))
	dec.DisallowUnknownFields()
	if err := dec.Decode(v); err != nil {
		return fmt.Errorf("cuerpo JSON inválido: %w", err)
	}
	// Segunda pasada: detectar JSON extra ({"a":1}{}).
	if dec.More() {
		return errors.New("cuerpo JSON inválido: contenido extra después del objeto")
	}
	return nil
}

// decodeJSONLarge — como decodeJSON pero con límite de body de 8 MB para
// payloads con imágenes en base64 (evidencias antes/después). El frontend
// comprime a 1280px y calidad 70 (~200-400 KB), así que 8 MB es holgado;
// el límite acota el DoS por cuerpos gigantes (S9).
func decodeJSONLarge(r *http.Request, v any) error {
	if r.Body == nil {
		return errors.New("cuerpo vacío")
	}
	defer r.Body.Close()

	dec := json.NewDecoder(http.MaxBytesReader(nil, r.Body, 8<<20))
	dec.DisallowUnknownFields()
	if err := dec.Decode(v); err != nil {
		return fmt.Errorf("cuerpo JSON inválido: %w", err)
	}
	if dec.More() {
		return errors.New("cuerpo JSON inválido: contenido extra después del objeto")
	}
	return nil
}

// UpdateFCMToken — paridad FCMController::updateToken.
func (h *AuthHandler) UpdateFCMToken(w http.ResponseWriter, r *http.Request) {
	u := middleware.UserFromCtx(r)
	if u == nil {
		httpx.Unauthenticated(w)
		return
	}
	var body struct {
		Token *string `json:"fcm_token"`
	}
	if err := decodeJSON(r, &body); err != nil || body.Token == nil || *body.Token == "" {
		httpx.ValidationErrors(w, httpx.SingleError("fcm_token",
			"El campo fcm token es obligatorio."))
		return
	}
	if err := h.db.WithContext(r.Context()).Model(&models.User{}).
		Where("id = ?", u.ID).
		Update("fcm_token", *body.Token).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}
	httpx.Message(w, http.StatusOK, "Token updated successfully")
}
