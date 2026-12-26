package models

import "time"

// Technician replica la tabla `technicians`. Decimal de Postgres se lee como
// float64 vía GORM (precisión suficiente para MVP; la BD conserva exactitud).
type Technician struct {
	ID              int64    `gorm:"primaryKey" json:"id"`
	UserID          int64    `gorm:"column:user_id" json:"user_id"`
	Specialty       *string  `gorm:"column:specialty" json:"specialty"`
	Availability    bool     `gorm:"column:availability" json:"availability"`
	Latitude        *float64 `gorm:"column:latitude" json:"latitude"`
	Longitude       *float64 `gorm:"column:longitude" json:"longitude"`
	Rating          float64  `gorm:"column:rating" json:"rating"`
	ServiceCenterID *int64   `gorm:"column:service_center_id" json:"service_center_id"`

	CreatedAt time.Time `gorm:"column:created_at" json:"created_at"`
	UpdatedAt time.Time `gorm:"column:updated_at" json:"updated_at"`

	User *User `gorm:"foreignKey:UserID;references:ID" json:"user,omitempty"`
}

func (Technician) TableName() string { return "technicians" }
