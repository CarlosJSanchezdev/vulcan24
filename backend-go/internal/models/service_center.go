package models

import "time"

// ServiceCenter replica la tabla `service_centers`. Decimal de Postgres se lee
// como float64 vía GORM (mismo criterio que Technician).
type ServiceCenter struct {
	ID        int64    `gorm:"primaryKey" json:"id"`
	UserID    int64    `gorm:"column:user_id" json:"user_id"`
	Name      string   `gorm:"column:name" json:"name"`
	Address   *string  `gorm:"column:address" json:"address"`
	Phone     *string  `gorm:"column:phone" json:"phone"`
	Latitude  *float64 `gorm:"column:latitude" json:"latitude"`
	Longitude *float64 `gorm:"column:longitude" json:"longitude"`
	IsActive  bool     `gorm:"column:is_active" json:"is_active"`

	CreatedAt time.Time `gorm:"column:created_at" json:"created_at"`
	UpdatedAt time.Time `gorm:"column:updated_at" json:"updated_at"`

	User *User `gorm:"foreignKey:UserID;references:ID" json:"user,omitempty"`
}

func (ServiceCenter) TableName() string { return "service_centers" }
