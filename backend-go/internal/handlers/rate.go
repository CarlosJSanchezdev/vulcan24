package handlers

import (
	"math"
	"net/http"
	"strings"
	"time"

	"gorm.io/gorm"

	"github.com/roadassist/backend/internal/dto"
	"github.com/roadassist/backend/internal/httpx"
	"github.com/roadassist/backend/internal/middleware"
	"github.com/roadassist/backend/internal/models"
	"github.com/roadassist/backend/internal/services"
)

type RateHandler struct {
	db       *gorm.DB
	calc     *services.RateCalculator
	nowClock func() time.Time
}

func NewRateHandler(db *gorm.DB, calc *services.RateCalculator) *RateHandler {
	return &RateHandler{db: db, calc: calc, nowClock: time.Now}
}

// validate — paridad StoreRateRequest + mensajes en español.
func (h *RateHandler) validate(f *dto.RateFields, serviceID int64, db *gorm.DB, serviceIDPrecheck bool) map[string][]string {
	errs := map[string][]string{}
	add := func(field, msg string) { errs[field] = append(errs[field], msg) }

	if f.BasePrice == nil {
		// Paridad StoreRateRequest: required. 0 es un valor válido (min:0).
		add("base_price", "El precio base es obligatorio")
	} else if v := *f.BasePrice; math.IsNaN(v) {
		add("base_price", "El precio base debe ser un número")
	} else if v < 0 {
		add("base_price", "El precio base no puede ser negativo")
	} else if v > 999999.99 {
		add("base_price", "El precio base no puede ser mayor a 999999.99")
	}

	if f.PerKmPrice != nil {
		switch {
		case *f.PerKmPrice < 0:
			add("per_km_price", "El recargo por km debe ser un número mayor o igual a 0")
		case *f.PerKmPrice > 999999.99:
			add("per_km_price", "El recargo por km no puede superar 999999.99")
		}
	}
	if f.PerHourPrice != nil {
		switch {
		case *f.PerHourPrice < 0:
			add("per_hour_price", "El recargo por hora debe ser un número mayor o igual a 0")
		case *f.PerHourPrice > 999999.99:
			add("per_hour_price", "El recargo por hora no puede superar 999999.99")
		}
	}
	if f.NightSurchargePct != nil && *f.NightSurchargePct > 100 {
		add("night_surcharge_pct", "El recargo nocturno no puede superar el 100%")
	}
	if f.WeekendSurchargePct != nil && *f.WeekendSurchargePct > 100 {
		add("weekend_surcharge_pct", "El recargo de fin de semana no puede superar el 100%")
	}

	if serviceIDPrecheck {
		if serviceID == 0 {
			add("service_id", "Debes seleccionar un servicio")
		} else {
			var count int64
			if err := db.Model(&models.Service{}).Where("id = ?", serviceID).Count(&count).Error; err != nil {
				add("service_id", "El servicio seleccionado no existe")
			} else if count == 0 {
				add("service_id", "El servicio seleccionado no existe")
			}
		}
	}

	if len(errs) == 0 {
		return nil
	}
	return errs
}

func (h *RateHandler) requireAdmin(w http.ResponseWriter, r *http.Request) bool {
	user := middleware.UserFromCtx(r)
	if user == nil {
		httpx.Unauthenticated(w)
		return false
	}
	if !user.IsAdmin() {
		httpx.Error(w, http.StatusForbidden, "Unauthorized")
		return false
	}
	return true
}

func (h *RateHandler) loadAdmin(w http.ResponseWriter, r *http.Request, pathID string) *models.Rate {
	if !h.requireAdmin(w, r) {
		return nil
	}
	id, err := idOf(pathID)
	if err != nil {
		httpx.ModelNotFound(w, "Rate", pathID)
		return nil
	}
	var rt models.Rate
	if err := h.db.WithContext(r.Context()).Preload("Service").First(&rt, id).Error; err != nil {
		httpx.ModelNotFound(w, "Rate", id)
		return nil
	}
	return &rt
}

// parseDate — paridad con la regla `date` de Laravel (YYYY-MM-DD).
func parseDate(raw *string) (*time.Time, bool) {
	if raw == nil || strings.TrimSpace(*raw) == "" {
		return nil, true
	}
	t, err := time.Parse("2006-01-02", strings.TrimSpace(*raw))
	if err != nil {
		return nil, false
	}
	return &t, true
}

func (h *RateHandler) Index(w http.ResponseWriter, r *http.Request) {
	if !h.requireAdmin(w, r) {
		return
	}

	var rates []models.Rate
	if err := h.db.WithContext(r.Context()).
		Preload("Service").
		Order("service_id ASC").
		Order("active DESC").
		Find(&rates).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}
	httpx.JSON(w, http.StatusOK, map[string]any{"data": dto.RateResources(rates)})
}

func (h *RateHandler) Show(w http.ResponseWriter, r *http.Request) {
	rt := h.loadAdmin(w, r, chiParam(r, "rate"))
	if rt == nil {
		return
	}
	httpx.JSON(w, http.StatusOK, map[string]any{"data": dto.RateResource(rt)})
}

func (h *RateHandler) Store(w http.ResponseWriter, r *http.Request) {
	if !h.requireAdmin(w, r) {
		return
	}

	var in dto.RateStoreRequest
	if err := decodeJSON(r, &in); err != nil {
		httpx.Error(w, http.StatusBadRequest, err.Error())
		return
	}
	if errs := h.validate(&in.RateFields, in.ServiceID, h.db, true); errs != nil {
		httpx.ValidationErrors(w, errs)
		return
	}

	effective, ok := parseDate(in.EffectiveFrom)
	if !ok {
		httpx.ValidationErrors(w, map[string][]string{
			"effective_from": {"El campo effective_from no es una fecha válida."},
		})
		return
	}

	rt := &models.Rate{
		ServiceID:           in.ServiceID,
		BasePrice:           *in.BasePrice,
		PerKmPrice:          zeroIfNil(in.PerKmPrice),
		PerHourPrice:        zeroIfNil(in.PerHourPrice),
		NightSurchargePct:   zeroIfNil(in.NightSurchargePct),
		WeekendSurchargePct: zeroIfNil(in.WeekendSurchargePct),
		Active:              isActiveOrDefault(in.Active),
		EffectiveFrom:       effective,
	}

	if err := h.db.WithContext(r.Context()).Create(rt).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}

	// Paridad Laravel: store carga el service para serializarlo en la respuesta.
	if err := h.db.WithContext(r.Context()).Preload("Service").First(rt, rt.ID).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}

	httpx.JSON(w, http.StatusCreated, map[string]any{
		"message": "Tarifa creada exitosamente",
		"data":    dto.RateResource(rt),
	})
}

func (h *RateHandler) Update(w http.ResponseWriter, r *http.Request) {
	rt := h.loadAdmin(w, r, chiParam(r, "rate"))
	if rt == nil {
		return
	}

	var in dto.RateUpdateRequest
	if err := decodeJSON(r, &in); err != nil {
		httpx.Error(w, http.StatusBadRequest, err.Error())
		return
	}

	var serviceID int64
	if in.ServiceID != nil {
		serviceID = *in.ServiceID
	}

	// Paridad: Laravel reutiliza StoreRateRequest en update → service_id y
	// base_price siguen siendo obligatorios aunque solo se actualice otro campo.
	if errs := h.validate(&dto.RateFields{
		BasePrice:           in.BasePrice,
		PerKmPrice:          in.PerKmPrice,
		PerHourPrice:        in.PerHourPrice,
		NightSurchargePct:   in.NightSurchargePct,
		WeekendSurchargePct: in.WeekendSurchargePct,
	}, serviceID, h.db, true); errs != nil {
		httpx.ValidationErrors(w, errs)
		return
	}

	rt.ServiceID = serviceID
	rt.BasePrice = *in.BasePrice
	if in.PerKmPrice != nil {
		rt.PerKmPrice = in.PerKmPrice
	}
	if in.PerHourPrice != nil {
		rt.PerHourPrice = in.PerHourPrice
	}
	if in.NightSurchargePct != nil {
		rt.NightSurchargePct = in.NightSurchargePct
	}
	if in.WeekendSurchargePct != nil {
		rt.WeekendSurchargePct = in.WeekendSurchargePct
	}
	if in.Active != nil {
		rt.Active = *in.Active
	}
	if in.EffectiveFrom != nil {
		effective, ok := parseDate(in.EffectiveFrom)
		if !ok {
			httpx.ValidationErrors(w, map[string][]string{
				"effective_from": {"El campo effective_from no es una fecha válida."},
			})
			return
		}
		rt.EffectiveFrom = effective
	}

	rt.PerKmPrice = zeroIfNil(rt.PerKmPrice)
	rt.PerHourPrice = zeroIfNil(rt.PerHourPrice)
	rt.NightSurchargePct = zeroIfNil(rt.NightSurchargePct)
	rt.WeekendSurchargePct = zeroIfNil(rt.WeekendSurchargePct)

	if err := h.db.WithContext(r.Context()).Save(rt).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}
	if err := h.db.WithContext(r.Context()).Preload("Service").First(rt, rt.ID).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}
	httpx.JSON(w, http.StatusOK, map[string]any{
		"message": "Tarifa actualizada exitosamente",
		"data":    dto.RateResource(rt),
	})
}

func (h *RateHandler) Destroy(w http.ResponseWriter, r *http.Request) {
	rt := h.loadAdmin(w, r, chiParam(r, "rate"))
	if rt == nil {
		return
	}
	if err := h.db.WithContext(r.Context()).Delete(rt).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}
	httpx.Message(w, http.StatusOK, "Tarifa eliminada exitosamente")
}

// Calculate — POST /api/rates/calculate. Paridad de RateController.
func (h *RateHandler) Calculate(w http.ResponseWriter, r *http.Request) {
	if !h.requireAdmin(w, r) {
		return
	}

	var in dto.RateCalculateRequest
	if err := decodeJSON(r, &in); err != nil {
		httpx.Error(w, http.StatusBadRequest, err.Error())
		return
	}

	errs := map[string][]string{}
	add := func(field, msg string) { errs[field] = append(errs[field], msg) }
	if in.RateID == 0 {
		add("rate_id", "El campo rate_id es obligatorio.")
	}
	if in.DistanceKm == nil {
		add("distance_km", "El campo distance_km es obligatorio.")
	} else if *in.DistanceKm < 0 {
		add("distance_km", "El campo distance_km debe ser al menos 0.")
	}
	if in.EstimatedHours == nil {
		add("estimated_hours", "El campo estimated_hours es obligatorio.")
	} else if *in.EstimatedHours < 0 {
		add("estimated_hours", "El campo estimated_hours debe ser al menos 0.")
	}
	if len(errs) > 0 {
		httpx.ValidationErrors(w, errs)
		return
	}

	var rt models.Rate
	if err := h.db.WithContext(r.Context()).First(&rt, in.RateID).Error; err != nil {
		httpx.ValidationErrors(w, map[string][]string{
			"rate_id": {"El campo rate_id es inválido."},
		})
		return
	}

	isNight := in.IsNight != nil && *in.IsNight
	isWeekend := in.IsWeekend != nil && *in.IsWeekend

	total := h.calc.Calculate(
		rt.BasePrice, fOrDefault(rt.PerKmPrice), fOrDefault(rt.PerHourPrice),
		fOrDefault(rt.NightSurchargePct), fOrDefault(rt.WeekendSurchargePct),
		*in.DistanceKm, *in.EstimatedHours,
		isNight, isWeekend,
	)

	httpx.JSON(w, http.StatusOK, map[string]any{
		"data": map[string]any{
			"rate_id":               rt.ID,
			"base_price":            rt.BasePrice,
			"per_km_price":          fOrDefault(rt.PerKmPrice),
			"per_hour_price":        fOrDefault(rt.PerHourPrice),
			"night_surcharge_pct":   fOrDefault(rt.NightSurchargePct),
			"weekend_surcharge_pct": fOrDefault(rt.WeekendSurchargePct),
			"total_price":           total,
		},
	})
}

func fOrDefault(p *float64) float64 {
	if p == nil {
		return 0
	}
	return *p
}

func isActiveOrDefault(p *bool) bool {
	return p != nil && *p
}

// zeroIfNil — las columnas rate no admiten NULL (DEFAULT 0 en Laravel):
// un puntero nil en el request se guarda como 0.
func zeroIfNil(p *float64) *float64 {
	if p == nil {
		zero := 0.0
		return &zero
	}
	return p
}
