package models

import "time"

// Rate replica la tabla `rates`.
type Rate struct {
	ID                  int64      `gorm:"primaryKey" json:"id"`
	ServiceID           int64      `gorm:"column:service_id" json:"service_id"`
	BasePrice           float64    `gorm:"column:base_price" json:"base_price"`
	PerKmPrice          *float64   `gorm:"column:per_km_price" json:"per_km_price"`
	PerHourPrice        *float64   `gorm:"column:per_hour_price" json:"per_hour_price"`
	NightSurchargePct   *float64   `gorm:"column:night_surcharge_pct" json:"night_surcharge_pct"`
	WeekendSurchargePct *float64   `gorm:"column:weekend_surcharge_pct" json:"weekend_surcharge_pct"`
	Active              bool       `gorm:"column:active" json:"active"`
	EffectiveFrom       *time.Time `gorm:"column:effective_from" json:"effective_from"`
	CreatedAt           time.Time  `gorm:"column:created_at" json:"created_at"`
	UpdatedAt           time.Time  `gorm:"column:updated_at" json:"updated_at"`

	Service *Service `gorm:"foreignKey:ServiceID;references:ID" json:"-"`
}
