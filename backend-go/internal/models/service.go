package models

import "time"

// Service replica la tabla `services`.
type Service struct {
	ID              int64     `gorm:"primaryKey" json:"id"`
	Name            string    `gorm:"column:name" json:"name"`
	Description     *string   `gorm:"column:description" json:"description"`
	BasePrice       float64   `gorm:"column:base_price" json:"base_price"`
	DurationMinutes int       `gorm:"column:duration_minutes" json:"duration_minutes"`
	IsActive        bool      `gorm:"column:is_active" json:"is_active"`
	CreatedAt       time.Time `gorm:"column:created_at" json:"created_at"`
	UpdatedAt       time.Time `gorm:"column:updated_at" json:"updated_at"`

	Rates []*Rate `gorm:"foreignKey:ServiceID;references:ID" json:"-"`
}

func (Service) TableName() string { return "services" }
