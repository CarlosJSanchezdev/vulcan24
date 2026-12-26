package models

import "time"

// User replica la tabla `users` de Laravel. Los punteros modelan columnas
// nullable. Password/remember_token nunca salen por JSON (hidden en Laravel).
type User struct {
	ID              int64      `gorm:"primaryKey" json:"id"`
	Name            string     `gorm:"column:name" json:"name"`
	Email           string     `gorm:"column:email" json:"email"`
	EmailVerifiedAt *time.Time `gorm:"column:email_verified_at" json:"email_verified_at"`
	Password        string     `gorm:"column:password" json:"-"`
	Phone           *string    `gorm:"column:phone" json:"phone"`
	Role            string     `gorm:"column:role" json:"role"`
	Photo           *string    `gorm:"column:photo" json:"photo"`
	Address         *string    `gorm:"column:address" json:"address"`
	Document        *string    `gorm:"column:document" json:"document"`
	RememberToken   *string    `gorm:"column:remember_token" json:"-"`
	FCMToken        *string    `gorm:"column:fcm_token" json:"fcm_token"`
	// F6: moto principal del usuario (se muestra en "Mis motos" y se edita en
	// el modal "Editar perfil").
	PrimaryVehicleID *int64 `gorm:"column:primary_vehicle_id" json:"primary_vehicle_id"`

	CreatedAt time.Time `gorm:"column:created_at" json:"created_at"`
	UpdatedAt time.Time `gorm:"column:updated_at" json:"updated_at"`

	// Eloquent serializa relaciones cargadas aunque sean null; mantener la clave.
	Technician *Technician `gorm:"foreignKey:UserID;references:ID" json:"technician"`
}

func (User) TableName() string { return "users" }

// Roles — paridad con los helpers isClient/isTechnician/... del modelo PHP.
const (
	RoleClient        = "client"
	RoleTechnician    = "technician"
	RoleServiceCenter = "service_center"
	RoleAdmin         = "admin"
)

func (u *User) IsClient() bool        { return u.Role == RoleClient }
func (u *User) IsTechnician() bool    { return u.Role == RoleTechnician }
func (u *User) IsServiceCenter() bool { return u.Role == RoleServiceCenter }
func (u *User) IsAdmin() bool         { return u.Role == RoleAdmin }
