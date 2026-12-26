package handlers

import (
	"fmt"
	"net/http"
	"time"

	"gorm.io/gorm"

	"github.com/roadassist/backend/internal/dto"
	"github.com/roadassist/backend/internal/httpx"
	"github.com/roadassist/backend/internal/middleware"
	"github.com/roadassist/backend/internal/models"
)

type VehicleHandler struct {
	db *gorm.DB
}

func NewVehicleHandler(db *gorm.DB) *VehicleHandler {
	return &VehicleHandler{db: db}
}

// validate replica StoreVehicleRequest. Devuelve mapa 422 paridad Laravel o nil.
func (h *VehicleHandler) validate(v *models.Vehicle, excludeID int64, now time.Time) map[string][]string {
	errs := map[string][]string{}
	add := func(f, m string) { errs[f] = append(errs[f], m) }

	if v.Brand == "" {
		add("brand", "El campo brand es obligatorio.")
	} else if len(v.Brand) > 100 {
		add("brand", "El campo brand no puede exceder 100 caracteres.")
	}
	if v.Model == "" {
		add("model", "El campo model es obligatorio.")
	} else if len(v.Model) > 100 {
		add("model", "El campo model no puede exceder 100 caracteres.")
	}

	maxYear := now.Year() + 1
	if v.Year == 0 {
		add("year", "El campo year es obligatorio.")
	} else if v.Year < 1900 || v.Year > maxYear {
		add("year", fmt.Sprintf("El campo year debe estar entre 1900 y %d.", maxYear))
	}

	if v.Plate == "" {
		add("plate", "El campo plate es obligatorio.")
	} else if len(v.Plate) > 20 {
		add("plate", "El campo plate no puede exceder 20 caracteres.")
	}

	switch v.FuelType {
	case "gasoline", "electric", "hybrid":
	case "":
		add("fuel_type", "El campo fuel_type es obligatorio.")
	default:
		add("fuel_type", "El campo fuel_type es inválido.")
	}

	switch v.VehicleType {
	case "car", "motorcycle":
	case "":
		add("vehicle_type", "El campo vehicle_type es obligatorio.")
	default:
		add("vehicle_type", "El campo vehicle_type es inválido.")
	}

	// F6: cilindraje y tipo de llanta (opcionales).
	if v.EngineCC != nil {
		if *v.EngineCC < 49 || *v.EngineCC > 8000 {
			add("engine_cc", "El campo engine_cc debe estar entre 49 y 8000.")
		}
	}
	if v.TireType != nil {
		switch *v.TireType {
		case "neumatico", "sellomatic", "tubeless", "camara":
		default:
			add("tire_type", "El campo tire_type es inválido.")
		}
	}

	if v.Plate != "" {
		q := h.db.Model(&models.Vehicle{}).Where("plate = ?", v.Plate)
		if excludeID > 0 {
			q = q.Where("id <> ?", excludeID)
		}
		var count int64
		if err := q.Count(&count).Error; err == nil && count > 0 {
			add("plate", "El plate ya ha sido registrado.")
		}
	}
	if len(errs) == 0 {
		return nil
	}
	return errs
}

func (h *VehicleHandler) Index(w http.ResponseWriter, r *http.Request) {
	user := middleware.UserFromCtx(r)
	if user == nil {
		httpx.Unauthenticated(w)
		return
	}

	var vehicles []models.Vehicle
	if err := h.db.WithContext(r.Context()).
		Where("user_id = ?", user.ID).
		Order("id ASC").
		Find(&vehicles).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}

	// Laravel: VehicleResource::collection → {"data":[...]}.
	httpx.JSON(w, http.StatusOK, map[string]any{"data": dto.VehicleResources(vehicles)})
}

func (h *VehicleHandler) Store(w http.ResponseWriter, r *http.Request) {
	user := middleware.UserFromCtx(r)
	if user == nil {
		httpx.Unauthenticated(w)
		return
	}

	var in dto.VehicleStoreRequest
	if err := decodeJSON(r, &in); err != nil {
		httpx.Error(w, http.StatusBadRequest, err.Error())
		return
	}

	v := &models.Vehicle{
		UserID:      user.ID,
		Brand:       in.Brand,
		Model:       in.Model,
		Year:        int(in.Year.Val),
		Plate:       in.Plate,
		FuelType:    in.FuelType,
		VehicleType: in.VehicleType,
	}
	if in.EngineCC != nil && in.EngineCC.Valid && in.EngineCC.Val > 0 {
		cc := int(in.EngineCC.Val)
		v.EngineCC = &cc
	}
	if in.TireType != nil && *in.TireType != "" {
		t := *in.TireType
		v.TireType = &t
	}
	if errs := h.validate(v, 0, time.Now()); errs != nil {
		httpx.ValidationErrors(w, errs)
		return
	}

	if err := h.db.WithContext(r.Context()).Create(v).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}

	httpx.JSON(w, http.StatusCreated, map[string]any{
		"message": "Vehicle created successfully",
		"vehicle": dto.VehicleResource(v),
	})
}

// loadOwned carga el vehículo por id; exige propiedad o responde 403/404.
// Paridad de VehicleController show/update/destroy (403 Unauthorized si no es suyo).
func (h *VehicleHandler) loadOwned(w http.ResponseWriter, r *http.Request, pathID string) *models.Vehicle {
	id, err := idOf(pathID)
	if err != nil {
		httpx.ModelNotFound(w, "Vehicle", pathID)
		return nil
	}

	var v models.Vehicle
	if err := h.db.WithContext(r.Context()).First(&v, id).Error; err != nil {
		httpx.ModelNotFound(w, "Vehicle", id)
		return nil
	}

	user := middleware.UserFromCtx(r)
	if user == nil || v.UserID != user.ID {
		httpx.Error(w, http.StatusForbidden, "Unauthorized")
		return nil
	}
	return &v
}

func (h *VehicleHandler) Show(w http.ResponseWriter, r *http.Request) {
	v := h.loadOwned(w, r, chiParam(r, "vehicle"))
	if v == nil {
		return
	}
	httpx.JSON(w, http.StatusOK, dto.VehicleResource(v))
}

func (h *VehicleHandler) Update(w http.ResponseWriter, r *http.Request) {
	v := h.loadOwned(w, r, chiParam(r, "vehicle"))
	if v == nil {
		return
	}

	var in dto.VehicleUpdateRequest
	if err := decodeJSON(r, &in); err != nil {
		httpx.Error(w, http.StatusBadRequest, err.Error())
		return
	}

	if in.Brand != nil {
		v.Brand = *in.Brand
	}
	if in.Model != nil {
		v.Model = *in.Model
	}
	if in.Year != nil {
		v.Year = int(in.Year.Val)
	}
	if in.Plate != nil {
		v.Plate = *in.Plate
	}
	if in.FuelType != nil {
		v.FuelType = *in.FuelType
	}
	if in.VehicleType != nil {
		v.VehicleType = *in.VehicleType
	}
	if in.EngineCC != nil {
		// 0 limpia el cilindraje (JSON no distingue "null" de "ausente" en el
		// DTO); cualquier otro valor se valida en validate().
		if in.EngineCC.Valid && in.EngineCC.Val == 0 {
			v.EngineCC = nil
		} else if in.EngineCC.Valid {
			cc := int(in.EngineCC.Val)
			v.EngineCC = &cc
		}
	}
	if in.TireType != nil {
		if *in.TireType == "" {
			v.TireType = nil
		} else {
			t := *in.TireType
			v.TireType = &t
		}
	}

	if errs := h.validate(v, v.ID, time.Now()); errs != nil {
		httpx.ValidationErrors(w, errs)
		return
	}

	if err := h.db.WithContext(r.Context()).Save(v).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}

	httpx.JSON(w, http.StatusOK, map[string]any{
		"message": "Vehicle updated successfully",
		"vehicle": dto.VehicleResource(v),
	})
}

func (h *VehicleHandler) Destroy(w http.ResponseWriter, r *http.Request) {
	v := h.loadOwned(w, r, chiParam(r, "vehicle"))
	if v == nil {
		return
	}
	if err := h.db.WithContext(r.Context()).Delete(v).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}
	httpx.Message(w, http.StatusOK, "Vehicle deleted successfully")
}
