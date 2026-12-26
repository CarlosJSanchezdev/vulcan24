package models

import "time"

// SOS — estados de una alerta Moto SOS.
const (
	SOSStatusActive   = "active"
	SOSStatusResolved = "resolved"
)

// SOSAlert — alerta Moto SOS con geolocalización (F6).
type SOSAlert struct {
	ID         int64      `gorm:"primaryKey" json:"id"`
	UserID     int64      `gorm:"column:user_id" json:"user_id"`
	VehicleID  *int64     `gorm:"column:vehicle_id" json:"vehicle_id"`
	Latitude   float64    `gorm:"column:latitude" json:"latitude"`
	Longitude  float64    `gorm:"column:longitude" json:"longitude"`
	Message    *string    `gorm:"column:message" json:"message"`
	Status     string     `gorm:"column:status" json:"status"`
	CreatedAt  time.Time  `gorm:"column:created_at" json:"created_at"`
	ResolvedAt *time.Time `gorm:"column:resolved_at" json:"resolved_at"`
}

func (SOSAlert) TableName() string { return "sos_alerts" }
