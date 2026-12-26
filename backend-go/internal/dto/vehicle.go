package dto

import (
	"strconv"
	"strings"
)

// FlexibleInt acepta número JSON o string numérico ("2020"):
// paridad de la regla `integer` de Laravel que aussi tolera strings numéricos.
type FlexibleInt struct {
	Val   int64
	Valid bool
}

func (f *FlexibleInt) UnmarshalJSON(b []byte) error {
	s := strings.Trim(strings.TrimSpace(string(b)), "\"")
	if s == "" || s == "null" {
		return nil
	}
	n, err := strconv.ParseInt(s, 10, 64)
	if err != nil {
		// JSON inválido como "abc": reportar como tipo inválido
		return &jsonTypeError{s}
	}
	f.Val, f.Valid = n, true
	return nil
}

type jsonTypeError struct{ raw string }

func (e *jsonTypeError) Error() string { return "número inválido: " + e.raw }

// VehicleStoreRequest — paridad StoreVehicleRequest.
type VehicleStoreRequest struct {
	Brand       string       `json:"brand"`
	Model       string       `json:"model"`
	Year        FlexibleInt  `json:"year"`
	Plate       string       `json:"plate"`
	FuelType    string       `json:"fuel_type"`
	VehicleType string       `json:"vehicle_type"`
	EngineCC    *FlexibleInt `json:"engine_cc"`
	TireType    *string      `json:"tire_type"`
}

// VehicleUpdateRequest — paridad UpdateVehicleRequest (todos "sometimes"):
// puntero nil = campo no enviado.
type VehicleUpdateRequest struct {
	Brand       *string      `json:"brand"`
	Model       *string      `json:"model"`
	Year        *FlexibleInt `json:"year"`
	Plate       *string      `json:"plate"`
	FuelType    *string      `json:"fuel_type"`
	VehicleType *string      `json:"vehicle_type"`
	// F6: cilindraje y tipo de llanta. `engine_cc: 0` o `tire_type: ""` limpian
	// el valor (null/ausente = no se modifica).
	EngineCC *FlexibleInt `json:"engine_cc"`
	TireType *string      `json:"tire_type"`
}
