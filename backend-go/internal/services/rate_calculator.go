package services

import (
	"time"
)

// RateCalculator — paridad con App\Services\RateCalculator:
// base + km precio * distancia + hora precio * horas, con recargos
// nocturno y de fin de semana calculados sobre el subtotal y redondeados
// a 2 decimales.
type RateCalculator struct {
	// now permite inyectar reloj en los tests (paridad Carbon).
	now func() time.Time
}

func NewRateCalculator() *RateCalculator {
	return &RateCalculator{now: time.Now}
}

func WithClock(now func() time.Time) *RateCalculator {
	return &RateCalculator{now: now}
}

type RateInput struct {
	BasePrice           float64
	PerKmPrice          float64
	PerHourPrice        float64
	NightSurchargePct   float64 // 0-100
	WeekendSurchargePct float64
}

func (c *RateCalculator) Calculate(
	base, perKm, perHour float64,
	nightPct, weekendPct float64,
	distanceKm, estimatedHours float64,
	isNight, isWeekend bool,
) float64 {
	subtotal := base + perKm*distanceKm + perHour*estimatedHours

	surcharges := 0.0
	if isNight {
		surcharges += subtotal * (nightPct / 100)
	}
	if isWeekend {
		surcharges += subtotal * (weekendPct / 100)
	}

	out := subtotal + surcharges
	return round2(out)
}

func (c *RateCalculator) IsNight(t time.Time) bool {
	return t.Hour() >= 21 || t.Hour() < 6
}

func (c *RateCalculator) IsWeekend(t time.Time) bool {
	d := t.Weekday()
	return d == time.Saturday || d == time.Sunday
}

func round2(v float64) float64 {
	// Paridad de PHP round(x, 2) para los valores de grano fino de este dominio.
	return float64(int64(v*100+copysignHalf(v))) / 100
}

func copysignHalf(v float64) float64 {
	if v < 0 {
		return -0.5
	}
	return 0.5
}
