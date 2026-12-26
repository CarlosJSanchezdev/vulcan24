package handlers

import (
	"bytes"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"strconv"
	"strings"

	"github.com/go-chi/chi/v5"

	"github.com/roadassist/backend/internal/httpx"
)

// Helpers de request compartidos por todos los handlers.

func chiParam(r *http.Request, name string) string {
	return chi.URLParam(r, name)
}

// idOf — paridad de route model binding: inválido → 404 genérico.
func idOf(raw string) (int64, error) {
	raw = strings.TrimSpace(raw)
	if raw == "" {
		return 0, errors.New("id vacío")
	}
	return strconv.ParseInt(raw, 10, 64)
}

func intOf(raw *string) (int, error) {
	if raw == nil {
		return 0, errors.New("año ausente")
	}
	n, err := strconv.Atoi(strings.TrimSpace(*raw))
	if err != nil {
		return 0, fmt.Errorf("year inválido: %w", err)
	}
	return n, nil
}

// requireID — parámetro {id} + 404 estilo Laravel ante valor inválido.
func requireID(w http.ResponseWriter, r *http.Request, model string) (int64, bool) {
	raw := chiParam(r, "id")
	id, err := idOf(raw)
	if err != nil {
		httpx.ModelNotFound(w, model, raw)
		return 0, false
	}
	return id, true
}

// decodeLooseJSON — decodifica el body a un mapa preservando tipos nativos
// (números → float64). Necesario donde Laravel valida en 2 pasos (authorize
// y luego rules con tipos estrictos por campo).
func decodeLooseJSON(r *http.Request, dst *map[string]any) error {
	buf, err := io.ReadAll(http.MaxBytesReader(nil, r.Body, 1<<20))
	if err == nil {
		defer func() { r.Body = http.NoBody }()
		r.Body = io.NopCloser(bytes.NewReader(buf))
	}
	if err := json.Unmarshal(buf, dst); err != nil {
		return fmt.Errorf("cuerpo JSON inválido: %w", err)
	}
	return nil
}

// validateNearbyQuery — lat/long required|numeric, radius nullable|numeric.
func validateNearbyQuery(qp url.Values) (lat, lon, radius float64, ok bool) {
	var latS, lonS, radS = qp.Get("latitude"), qp.Get("longitude"), qp.Get("radius")
	var bad bool
	if latS == "" {
		bad = true
	} else if v, err := strconv.ParseFloat(latS, 64); err != nil {
		bad = true
	} else {
		lat = v
	}
	if lonS == "" {
		bad = true
	} else if v, err := strconv.ParseFloat(lonS, 64); err != nil {
		bad = true
	} else {
		lon = v
	}
	if radS != "" {
		if v, err := strconv.ParseFloat(radS, 64); err != nil {
			bad = true
		} else {
			radius = v
		}
	}
	return lat, lon, radius, !bad
}
