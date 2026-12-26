package models

import "time"

// EmergencyContact — contacto de emergencia del usuario para Moto SOS (F6).
type EmergencyContact struct {
	ID           int64     `gorm:"primaryKey" json:"id"`
	UserID       int64     `gorm:"column:user_id" json:"user_id"`
	Name         string    `gorm:"column:name" json:"name"`
	Phone        string    `gorm:"column:phone" json:"phone"`
	Relationship *string   `gorm:"column:relationship" json:"relationship"`
	CreatedAt    time.Time `gorm:"column:created_at" json:"created_at"`
	UpdatedAt    time.Time `gorm:"column:updated_at" json:"updated_at"`
}

func (EmergencyContact) TableName() string { return "emergency_contacts" }
