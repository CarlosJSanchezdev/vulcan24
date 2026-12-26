package handlers

import (
	"errors"
	"net/http"

	"gorm.io/gorm"

	"github.com/roadassist/backend/internal/dto"
	"github.com/roadassist/backend/internal/httpx"
	"github.com/roadassist/backend/internal/middleware"
	"github.com/roadassist/backend/internal/models"
)

// TechnicianHandler — paridad de TechnicianController.
type TechnicianHandler struct {
	db *gorm.DB
}

func NewTechnicianHandler(db *gorm.DB) *TechnicianHandler {
	return &TechnicianHandler{db: db}
}

// Index — solo disponibles, con user (paridad where availability=true).
func (h *TechnicianHandler) Index(w http.ResponseWriter, r *http.Request) {
	u := middleware.UserFromCtx(r)
	if u == nil {
		httpx.Unauthenticated(w)
		return
	}
	var techs []models.Technician
	if err := h.db.WithContext(r.Context()).
		Where("availability = ?", true).
		Order("id ASC").
		Preload("User").
		Find(&techs).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}
	// Laravel: TechnicianResource::collection → {"data":[...]}.
	httpx.JSON(w, http.StatusOK, map[string]any{"data": dto.TechnicianResources(techs)})
}

var nearbyLatLongErr = httpx.SingleError("latitude", "El campo latitude es obligatorio.")

// Nearby — técnicos disponibles en radio (km, default 50), orden distancia.
// PostGIS ST_DWithin reemplaza el Haversine con índice GiST; paridad del
// orden ASC y TechnicianResource. NOTA: el PHP histórico tenía un 500
// (having distance sin GROUP BY) — ya corregido; aquí la geometría nativa.
func (h *TechnicianHandler) Nearby(w http.ResponseWriter, r *http.Request) {
	u := middleware.UserFromCtx(r)
	if u == nil {
		httpx.Unauthenticated(w)
		return
	}

	qp := r.URL.Query()
	lat, lon, radius, vok := validateNearbyQuery(qp)
	if !vok {
		httpx.ValidationErrors(w, nearbyLatLongErr)
		return
	}
	if radius <= 0 {
		radius = 50
	}

	var techs []models.Technician
	if err := h.db.WithContext(r.Context()).
		Where("availability = ?", true).
		Where("latitude IS NOT NULL AND longitude IS NOT NULL").
		// ST_DWithin sobre geography: radio en metros
		Where("ST_DWithin(location, ST_MakePoint(?, ?)::geography, ?)",
			lon, lat, radius*1000).
		// distance_km para ORDER BY (misma semántica del ORDER BY distance PHP)
		Order(gorm.Expr("ST_Distance(location, ST_MakePoint(?, ?)::geography) ASC", lon, lat)).
		Preload("User").
		Find(&techs).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}
	// Laravel: TechnicianResource::collection → {"data":[...]}.
	httpx.JSON(w, http.StatusOK, map[string]any{"data": dto.TechnicianResources(techs)})
}

func (h *TechnicianHandler) Show(w http.ResponseWriter, r *http.Request) {
	u := middleware.UserFromCtx(r)
	if u == nil {
		httpx.Unauthenticated(w)
		return
	}
	tech, ok := h.findByParam(w, r)
	if !ok {
		return
	}
	_ = h.db.WithContext(r.Context()).Preload("User").First(tech, tech.ID).Error
	httpx.JSON(w, http.StatusOK, dto.TechnicianResource(tech))
}

func (h *TechnicianHandler) UpdateLocation(w http.ResponseWriter, r *http.Request) {
	h.updateOwned(w, r, func(tech *models.Technician, body map[string]any) bool {
		lat, latOK := body["latitude"]
		lon, lonOK := body["longitude"]
		latF, latIsNum := lat.(float64)
		lonF, lonIsNum := lon.(float64)
		if !latOK || !latIsNum || !lonOK || !lonIsNum {
			httpx.ValidationErrors(w, httpx.SingleError("latitude", "El campo latitude es obligatorio."))
			return false
		}
		tech.Latitude = &latF
		tech.Longitude = &lonF
		if err := h.db.WithContext(r.Context()).Model(tech).Updates(map[string]any{
			"latitude":  latF,
			"longitude": lonF,
		}).Error; err != nil {
			httpx.Error(w, http.StatusInternalServerError, "Error interno")
			return false
		}
		httpx.JSON(w, http.StatusOK, map[string]any{
			"message":    "Location updated successfully",
			"technician": dto.TechnicianResource(tech),
		})
		return true
	})
}

func (h *TechnicianHandler) UpdateStatus(w http.ResponseWriter, r *http.Request) {
	h.updateOwned(w, r, func(tech *models.Technician, body map[string]any) bool {
		av, ok := body["availability"].(bool)
		if !ok {
			httpx.ValidationErrors(w, httpx.SingleError("availability", "El campo disponibilidad es obligatorio."))
			return false
		}
		tech.Availability = av
		if err := h.db.WithContext(r.Context()).Model(tech).
			Update("availability", av).Error; err != nil {
			httpx.Error(w, http.StatusInternalServerError, "Error interno")
			return false
		}
		httpx.JSON(w, http.StatusOK, map[string]any{
			"message":    "Status updated successfully",
			"technician": dto.TechnicianResource(tech),
		})
		return true
	})
}

// updateOwned — authorize owner + decode + callback de paridad.
func (h *TechnicianHandler) updateOwned(w http.ResponseWriter, r *http.Request,
	do func(tech *models.Technician, body map[string]any) bool) {
	u := middleware.UserFromCtx(r)
	if u == nil {
		httpx.Unauthenticated(w)
		return
	}
	tech, ok := h.findByParam(w, r)
	if !ok {
		return
	}
	if u.Technician == nil || tech.UserID != u.ID {
		httpx.Error(w, http.StatusForbidden, "Unauthorized")
		return
	}
	body := map[string]any{}
	if err := decodeLooseJSON(r, &body); err != nil {
		httpx.Error(w, http.StatusUnprocessableEntity, "Datos inválidos")
		return
	}
	if !do(tech, body) {
		return
	}
}

func (h *TechnicianHandler) findByParam(w http.ResponseWriter, r *http.Request) (*models.Technician, bool) {
	id, ok := requireID(w, r, "Technician")
	if !ok {
		return nil, false
	}
	var tech models.Technician
	if err := h.db.WithContext(r.Context()).First(&tech, id).Error; err != nil {
		if errors.Is(err, gorm.ErrRecordNotFound) {
			httpx.ModelNotFound(w, "Technician", id)
			return nil, false
		}
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return nil, false
	}
	return &tech, true
}
