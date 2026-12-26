package server_test

import (
	"compress/gzip"
	"encoding/json"
	"io"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/roadassist/backend/internal/auth"
	"github.com/roadassist/backend/internal/config"
	"github.com/roadassist/backend/internal/server"
	"github.com/roadassist/backend/internal/services"
)

func newTestServer(t *testing.T, ratePerMin int) http.Handler {
	t.Helper()
	cfg := &config.Config{
		AppEnv:             "test",
		Port:               "0",
		RateLimitPerMinute: ratePerMin,
		JWTTTLMinutes:      60,
		BcryptRounds:       10,
	}
	// Los tests de humo no tocan DB ni auth; se pasan dependencias nulas.
	return server.New(cfg, nil, auth.NewManager("test-secret", time.Hour, nil), services.NewRateCalculator())
}

func TestUpEndpoint(t *testing.T) {
	h := newTestServer(t, 300)
	req := httptest.NewRequest(http.MethodGet, "/up", nil)
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)

	if rec.Code != http.StatusOK {
		t.Fatalf("esperaba 200, got %d", rec.Code)
	}
	if body := rec.Body.String(); body != "ok" {
		t.Fatalf("esperaba body 'ok', got %q", body)
	}
}

func TestAPIHealth(t *testing.T) {
	h := newTestServer(t, 300)
	req := httptest.NewRequest(http.MethodGet, "/api/health", nil)
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)

	if rec.Code != http.StatusOK {
		t.Fatalf("esperaba 200, got %d", rec.Code)
	}
	var parsed map[string]string
	if err := json.Unmarshal(rec.Body.Bytes(), &parsed); err != nil {
		t.Fatalf("cuerpo no es JSON válido: %v", err)
	}
	if parsed["status"] != "ok" {
		t.Fatalf("status != ok: %q", parsed["status"])
	}
}

func TestGzipCompression(t *testing.T) {
	h := newTestServer(t, 300)
	req := httptest.NewRequest(http.MethodGet, "/api/health", nil)
	req.Header.Set("Accept-Encoding", "gzip")
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)

	if enc := rec.Header().Get("Content-Encoding"); enc != "gzip" {
		t.Fatalf("esperaba Content-Encoding gzip, got %q (headers: %v)", enc, rec.Header())
	}

	zr, err := gzip.NewReader(rec.Body)
	if err != nil {
		t.Fatalf("cuerpo no es gzip válido: %v", err)
	}
	defer zr.Close()
	plain, err := io.ReadAll(zr)
	if err != nil {
		t.Fatalf("leyendo gzip: %v", err)
	}
	var parsed map[string]string
	if err := json.Unmarshal(plain, &parsed); err != nil {
		t.Fatalf("cuerpo gzip no contiene JSON válido: %v (%q)", err, string(plain))
	}
	if parsed["status"] != "ok" {
		t.Fatalf("status descomprimido != ok: %q", parsed["status"])
	}
}

func TestNoGzipWithoutAcceptEncoding(t *testing.T) {
	h := newTestServer(t, 300)
	req := httptest.NewRequest(http.MethodGet, "/api/health", nil)
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)

	if enc := rec.Header().Get("Content-Encoding"); enc != "" {
		t.Fatalf("no debería comprimir sin Accept-Encoding, got %q", enc)
	}
	if strings.Contains(rec.Header().Get("Content-Type"), "application/json") == false {
		t.Fatalf("ContentType inesperado: %q", rec.Header().Get("Content-Type"))
	}
}

func TestCORSOptions(t *testing.T) {
	h := newTestServer(t, 300)
	req := httptest.NewRequest(http.MethodOptions, "/api/health", nil)
	req.Header.Set("Origin", "http://localhost:8080")
	req.Header.Set("Access-Control-Request-Method", "POST")
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)

	// rs/cors responde preflight con 204 No Content (RFC flush) — válido.
	if rec.Code != http.StatusOK && rec.Code != http.StatusNoContent {
		t.Fatalf("preflight esperaba 200/204, got %d", rec.Code)
	}
	// Origen permitido (localhost) → se refleja el origen, ya no `*`.
	if got := rec.Header().Get("Access-Control-Allow-Origin"); got != "http://localhost:8080" {
		t.Fatalf("ACAO inesperado: %q", got)
	}
}

// S8: un tercero no debe recibir Access-Control-Allow-Origin.
func TestCORSRejectsThirdPartyOrigin(t *testing.T) {
	h := newTestServer(t, 300)
	req := httptest.NewRequest(http.MethodOptions, "/api/health", nil)
	req.Header.Set("Origin", "https://evil.example")
	req.Header.Set("Access-Control-Request-Method", "POST")
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)

	if got := rec.Header().Get("Access-Control-Allow-Origin"); got != "" {
		t.Fatalf("un tercero no debe recibir ACAO, got %q", got)
	}
}

func TestRateLimit429(t *testing.T) {
	h := newTestServer(t, 2) // 2 peticiones por minuto
	for i := 0; i < 2; i++ {
		req := httptest.NewRequest(http.MethodGet, "/api/health", nil)
		req.RemoteAddr = "10.0.0.1:5000"
		rec := httptest.NewRecorder()
		h.ServeHTTP(rec, req)
		if rec.Code != http.StatusOK {
			t.Fatalf("iteración %d: esperaba 200, got %d", i, rec.Code)
		}
	}

	req := httptest.NewRequest(http.MethodGet, "/api/health", nil)
	req.RemoteAddr = "10.0.0.1:5000"
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)

	if rec.Code != http.StatusTooManyRequests {
		t.Fatalf("petición 3 esperaba 429, got %d", rec.Code)
	}
}

func TestRateLimitPerKey(t *testing.T) {
	h := newTestServer(t, 2)
	for i := 0; i < 2; i++ {
		req := httptest.NewRequest(http.MethodGet, "/api/health", nil)
		req.RemoteAddr = "10.0.0.2:5000"
		rec := httptest.NewRecorder()
		h.ServeHTTP(rec, req)
		if rec.Code != http.StatusOK {
			t.Fatalf("segundo cliente %d: esperaba 200, got %d", i, rec.Code)
		}
	}
}
