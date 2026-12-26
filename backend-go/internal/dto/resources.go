package dto

import (
	"strconv"
	"time"

	"github.com/roadassist/backend/internal/models"
)

// VehicleOut — paridad con VehicleResource (sin user_id ni updated_at).
type VehicleOut struct {
	ID          int64  `json:"id"`
	Brand       string `json:"brand"`
	Model       string `json:"model"`
	Year        int    `json:"year"`
	Plate       string `json:"plate"`
	FuelType    string `json:"fuel_type"`
	VehicleType string `json:"vehicle_type"`
	// F6 (claves añadidas; opcionales/null para datos previos).
	EngineCC  *int    `json:"engine_cc"`
	TireType  *string `json:"tire_type"`
	CreatedAt string  `json:"created_at"`
}

func VehicleResource(v *models.Vehicle) VehicleOut {
	return VehicleOut{
		ID:          v.ID,
		Brand:       v.Brand,
		Model:       v.Model,
		Year:        v.Year,
		Plate:       v.Plate,
		FuelType:    v.FuelType,
		VehicleType: v.VehicleType,
		EngineCC:    v.EngineCC,
		TireType:    v.TireType,
		CreatedAt:   ISO(v.CreatedAt),
	}
}

func VehicleResources(vs []models.Vehicle) []VehicleOut {
	out := make([]VehicleOut, 0, len(vs))
	for i := range vs {
		out = append(out, VehicleResource(&vs[i]))
	}
	return out
}

// ServiceOut — paridad con ServiceResource.
type ServiceOut struct {
	ID              int64   `json:"id"`
	Name            string  `json:"name"`
	Description     *string `json:"description"`
	BasePrice       string  `json:"base_price"`
	DurationMinutes int     `json:"duration_minutes"`
	IsActive        bool    `json:"is_active"`
	CreatedAt       string  `json:"created_at"`
}

func ServiceResource(s *models.Service) ServiceOut {
	return ServiceOut{
		ID:              s.ID,
		Name:            s.Name,
		Description:     s.Description,
		BasePrice:       Decimal(s.BasePrice, 2),
		DurationMinutes: s.DurationMinutes,
		IsActive:        s.IsActive,
		CreatedAt:       ISO(s.CreatedAt),
	}
}

func ServiceResources(ss []models.Service) []ServiceOut {
	out := make([]ServiceOut, 0, len(ss))
	for i := range ss {
		out = append(out, ServiceResource(&ss[i]))
	}
	return out
}

// RateOut — paridad con RateResource (service embebido con id+name).
type RateOut struct {
	ID                  int64          `json:"id"`
	ServiceID           int64          `json:"service_id"`
	Service             *ServiceRefOut `json:"service"`
	BasePrice           float64        `json:"base_price"`
	PerKmPrice          *float64       `json:"per_km_price"`
	PerHourPrice        *float64       `json:"per_hour_price"`
	NightSurchargePct   *float64       `json:"night_surcharge_pct"`
	WeekendSurchargePct *float64       `json:"weekend_surcharge_pct"`
	Active              bool           `json:"active"`
	EffectiveFrom       *string        `json:"effective_from"`
	CreatedAt           string         `json:"created_at"`
	UpdatedAt           string         `json:"updated_at"`
}

type ServiceRefOut struct {
	ID   int64  `json:"id"`
	Name string `json:"name"`
}

func RateResource(rt *models.Rate) RateOut {
	out := RateOut{
		ID:                  rt.ID,
		ServiceID:           rt.ServiceID,
		BasePrice:           rt.BasePrice,
		PerKmPrice:          rt.PerKmPrice,
		PerHourPrice:        rt.PerHourPrice,
		NightSurchargePct:   rt.NightSurchargePct,
		WeekendSurchargePct: rt.WeekendSurchargePct,
		Active:              rt.Active,
		CreatedAt:           ISO(rt.CreatedAt),
		UpdatedAt:           ISO(rt.UpdatedAt),
	}
	if rt.Service != nil {
		out.Service = &ServiceRefOut{ID: rt.Service.ID, Name: rt.Service.Name}
	}
	if rt.EffectiveFrom != nil {
		s := rt.EffectiveFrom.Format("2006-01-02")
		out.EffectiveFrom = &s
	}
	return out
}

func RateResources(rs []models.Rate) []RateOut {
	out := make([]RateOut, 0, len(rs))
	for i := range rs {
		out = append(out, RateResource(&rs[i]))
	}
	return out
}

// Decimal replica el cast Eloquent `decimal:N` (Laravel serializa string).
func Decimal(v float64, places int) string {
	return strconv.FormatFloat(v, 'f', places, 64)
}

// DecimalPtr — versión nullable.
func DecimalPtr(v *float64, places int) *string {
	if v == nil {
		return nil
	}
	s := Decimal(*v, places)
	return &s
}

func ISO(t time.Time) string {
	return t.UTC().Format("2006-01-02T15:04:05.000000Z07:00")
}
