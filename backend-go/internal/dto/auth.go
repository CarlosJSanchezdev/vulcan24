package dto

import (
	"time"

	"github.com/roadassist/backend/internal/models"
)

// ---------- Requests: paridad con Validator/StoreXxxRequest ----------

type LoginRequest struct {
	Email    string `json:"email" validate:"required,email"`
	Password string `json:"password" validate:"required"`
}

type ForgotPasswordRequest struct {
	Email string `json:"email" validate:"required,email"`
}

type RegisterRequest struct {
	Name                 string `json:"name" validate:"required,max=255"`
	Email                string `json:"email" validate:"required,email,max=255"`
	Password             string `json:"password" validate:"required,min=6"`
	PasswordConfirmation string `json:"password_confirmation" validate:"required_with=Password,eqfield=Password"`
	Phone                string `json:"phone" validate:"omitempty,max=20"`
	Role                 string `json:"role" validate:"omitempty,oneof=client technician service_center"`
}

// ---------- Responses ----------

// TechnicianOut replica el JSON listar de un modelo Eloquent Technician.
type TechnicianOut struct {
	ID              int64   `json:"id"`
	UserID          int64   `json:"user_id"`
	Specialty       *string `json:"specialty"`
	Availability    bool    `json:"availability"`
	Latitude        *string `json:"latitude"`
	Longitude       *string `json:"longitude"`
	Rating          string  `json:"rating"`
	ServiceCenterID *int64  `json:"service_center_id"`
	CreatedAt       string  `json:"created_at"`
	UpdatedAt       string  `json:"updated_at"`
}

// UserOut replica el JSON de AuthController@me: columnas de users + relación.
// Password/remember_token ocultos (-> `hidden` de Laravel).
type UserOut struct {
	ID              int64   `json:"id"`
	Name            string  `json:"name"`
	Email           string  `json:"email"`
	EmailVerifiedAt *string `json:"email_verified_at"`
	Phone           *string `json:"phone"`
	Role            string  `json:"role"`
	Photo           *string `json:"photo"`
	Address         *string `json:"address"`
	Document        *string `json:"document"`
	FCMToken        *string `json:"fcm_token"`
	// F6: moto principal del usuario.
	PrimaryVehicleID *int64         `json:"primary_vehicle_id"`
	CreatedAt        string         `json:"created_at"`
	UpdatedAt        string         `json:"updated_at"`
	Technician       *TechnicianOut `json:"technician"`
}

func isoPtr(t *time.Time) *string {
	if t == nil {
		return nil
	}
	s := ISO(*t)
	return &s
}

// RegisteredUserOut replica el modelo Eloquent recién creado en register:
// solo los atributos asignados + id/timestamps (Laravel no re-selecciona la
// fila, así que photo/address/document/email_verified_at/fcm_token no salen),
// y `technician` solo si role=technician (load('technician')).
type RegisteredUserOut struct {
	ID         int64          `json:"id"`
	Name       string         `json:"name"`
	Email      string         `json:"email"`
	Phone      *string        `json:"phone"`
	Role       string         `json:"role"`
	CreatedAt  string         `json:"created_at"`
	UpdatedAt  string         `json:"updated_at"`
	Technician *TechnicianOut `json:"technician,omitempty"`
}

func (u *RegisteredUserOut) FromUser(in *models.User) *RegisteredUserOut {
	*u = RegisteredUserOut{
		ID:        in.ID,
		Name:      in.Name,
		Email:     in.Email,
		Phone:     in.Phone,
		Role:      in.Role,
		CreatedAt: ISO(in.CreatedAt),
		UpdatedAt: ISO(in.UpdatedAt),
	}
	if in.Technician != nil && in.Technician.ID != 0 {
		t := technicianOut(in.Technician)
		u.Technician = &t
	}
	return u
}

func technicianOut(t *models.Technician) TechnicianOut {
	return TechnicianOut{
		ID:              t.ID,
		UserID:          t.UserID,
		Specialty:       t.Specialty,
		Availability:    t.Availability,
		Latitude:        DecimalPtr(t.Latitude, 8),
		Longitude:       DecimalPtr(t.Longitude, 8),
		Rating:          Decimal(t.Rating, 2),
		ServiceCenterID: t.ServiceCenterID,
		CreatedAt:       ISO(t.CreatedAt),
		UpdatedAt:       ISO(t.UpdatedAt),
	}
}

func (u *UserOut) FromUser(in *models.User) *UserOut {
	out := &UserOut{
		ID:               in.ID,
		Name:             in.Name,
		Email:            in.Email,
		EmailVerifiedAt:  isoPtr(in.EmailVerifiedAt),
		Phone:            in.Phone,
		Role:             in.Role,
		Photo:            in.Photo,
		Address:          in.Address,
		Document:         in.Document,
		FCMToken:         in.FCMToken,
		PrimaryVehicleID: in.PrimaryVehicleID,
		CreatedAt:        ISO(in.CreatedAt),
		UpdatedAt:        ISO(in.UpdatedAt),
	}
	if in.Technician != nil && in.Technician.ID != 0 {
		t := technicianOut(in.Technician)
		out.Technician = &t
	}
	return out
}
