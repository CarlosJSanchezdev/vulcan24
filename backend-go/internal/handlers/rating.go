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

// RatingHandler — paridad de RatingController (solo store).
type RatingHandler struct {
	db *gorm.DB
}

func NewRatingHandler(db *gorm.DB) *RatingHandler {
	return &RatingHandler{db: db}
}

type ratingStoreRequest struct {
	ServiceRequestID *int64  `json:"service_request_id"`
	Score            *int    `json:"score"`
	Comment          *string `json:"comment"`
}

func (h *RatingHandler) Store(w http.ResponseWriter, r *http.Request) {
	u := middleware.UserFromCtx(r)
	if u == nil {
		httpx.Unauthenticated(w)
		return
	}

	var in ratingStoreRequest
	if err := decodeJSON(r, &in); err != nil {
		httpx.Error(w, http.StatusUnprocessableEntity, "Datos inválidos")
		return
	}

	errs := map[string][]string{}
	if in.ServiceRequestID == nil {
		errs["service_request_id"] = []string{"El campo service request id es obligatorio."}
	} else {
		var cnt int64
		h.db.WithContext(r.Context()).Model(&models.ServiceRequest{}).
			Where("id = ?", *in.ServiceRequestID).Count(&cnt)
		if cnt == 0 {
			errs["service_request_id"] = []string{"El service request id seleccionado no es válido."}
		}
	}
	if in.Score == nil {
		errs["score"] = []string{"El campo score es obligatorio."}
	} else if *in.Score < 1 || *in.Score > 5 {
		errs["score"] = []string{"El campo score debe estar entre 1 y 5."}
	}
	if in.Comment != nil && len(*in.Comment) > 1000 {
		errs["comment"] = []string{"El campo comment no puede exceder 1000 caracteres."}
	}
	if len(errs) > 0 {
		httpx.ValidationErrors(w, errs)
		return
	}

	var sr models.ServiceRequest
	if err := h.db.WithContext(r.Context()).
		Preload("Technician").
		Preload("Ratings").
		First(&sr, *in.ServiceRequestID).Error; err != nil {
		if errors.Is(err, gorm.ErrRecordNotFound) {
			httpx.ModelNotFound(w, "ServiceRequest", *in.ServiceRequestID)
			return
		}
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}

	if sr.UserID != u.ID {
		httpx.Error(w, http.StatusForbidden, "Unauthorized")
		return
	}
	if sr.Status != models.StatusFinished {
		httpx.Error(w, http.StatusUnprocessableEntity, "Service must be finished to rate")
		return
	}
	// ratings()->exists()
	if len(sr.Ratings) > 0 {
		httpx.Error(w, http.StatusUnprocessableEntity, "Service already rated")
		return
	}

	rating := models.Rating{
		ServiceRequestID: sr.ID,
		RaterID:          u.ID,
		Score:            *in.Score,
		Comment:          srNotes(in.Comment),
	}
	if err := h.db.WithContext(r.Context()).Create(&rating).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}

	// Recalcular promedio del técnico (round(avg(score),2)) cuando hay técnico.
	if sr.Technician != nil && sr.Technician.ID != 0 {
		var avg *float64
		h.db.WithContext(r.Context()).Raw(`
			SELECT AVG(r.score) FROM ratings r
			JOIN service_requests sr ON sr.id = r.service_request_id
			WHERE sr.technician_id = ?`, sr.Technician.ID).Scan(&avg)
		if avg != nil {
			rounded := float64(int(*avg*100+0.5)) / 100 // round(a,2) — matemática SQL
			if err := h.db.WithContext(r.Context()).Model(&models.Technician{}).
				Where("id = ?", sr.Technician.ID).
				Update("rating", rounded).Error; err != nil {
				httpx.Error(w, http.StatusInternalServerError, "Error interno")
				return
			}
		}
	}

	httpx.JSON(w, http.StatusCreated, map[string]any{
		"message": "Rating submitted successfully",
		"rating":  dto.RatingResource(&rating),
	})
}

func srNotes(c *string) *string { return c }
