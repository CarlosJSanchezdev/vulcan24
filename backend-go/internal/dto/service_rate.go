package dto

// ServiceStoreRequest — paridad StoreServiceRequest.
type ServiceStoreRequest struct {
	Name            string  `json:"name"`
	Description     string  `json:"description"`
	BasePrice       float64 `json:"base_price"`
	DurationMinutes *int    `json:"duration_minutes"`
	IsActive        *bool   `json:"is_active"`
}

// ServiceUpdateRequest — paridad UpdateServiceRequest ("sometimes").
type ServiceUpdateRequest struct {
	Name            *string  `json:"name"`
	Description     *string  `json:"description"`
	BasePrice       *float64 `json:"base_price"`
	DurationMinutes *int     `json:"duration_minutes"`
	IsActive        *bool    `json:"is_active"`
}

// RateFields — canon común de campos numéricos de Rate (store/update).
// BasePrice es puntero para distinguir "ausente" (requerido) de 0 (válido).
type RateFields struct {
	BasePrice           *float64 `json:"base_price"`
	PerKmPrice          *float64 `json:"per_km_price"`
	PerHourPrice        *float64 `json:"per_hour_price"`
	NightSurchargePct   *float64 `json:"night_surcharge_pct"`
	WeekendSurchargePct *float64 `json:"weekend_surcharge_pct"`
}

type RateStoreRequest struct {
	RateFields
	ServiceID     int64   `json:"service_id"`
	Active        *bool   `json:"active"`
	EffectiveFrom *string `json:"effective_from"`
}

// RateUpdateRequest — Laravel reutiliza StoreRateRequest en update, así que
// service_id y base_price siguen siendo obligatorios aunque solo se actualice
// otro campo (ver RateController::update).
type RateUpdateRequest struct {
	ServiceID           *int64   `json:"service_id"`
	BasePrice           *float64 `json:"base_price"`
	PerKmPrice          *float64 `json:"per_km_price"`
	PerHourPrice        *float64 `json:"per_hour_price"`
	NightSurchargePct   *float64 `json:"night_surcharge_pct"`
	WeekendSurchargePct *float64 `json:"weekend_surcharge_pct"`
	Active              *bool    `json:"active"`
	EffectiveFrom       *string  `json:"effective_from"`
}

// RateCalculateRequest — paridad POST /api/rates/calculate.
type RateCalculateRequest struct {
	RateID         int64    `json:"rate_id"`
	DistanceKm     *float64 `json:"distance_km"`
	EstimatedHours *float64 `json:"estimated_hours"`
	IsNight        *bool    `json:"is_night"`
	IsWeekend      *bool    `json:"is_weekend"`
}
