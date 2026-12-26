package middleware_test

import (
	"net/http"
	"net/http/httptest"
	"testing"

	appmw "github.com/roadassist/backend/internal/middleware"
)

func remoteAddrHandler() http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		_, _ = w.Write([]byte(r.RemoteAddr))
	})
}

func TestTrustedProxyIgnoresHeadersFromUntrustedPeer(t *testing.T) {
	h := appmw.TrustedProxy(nil)(remoteAddrHandler())

	req := httptest.NewRequest(http.MethodGet, "/", nil)
	req.RemoteAddr = "192.168.1.50:1234"
	req.Header.Set("X-Forwarded-For", "203.0.113.9")
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)

	if got := rec.Body.String(); got != "192.168.1.50:1234" {
		t.Fatalf("sin proxy de confianza debe ignorar XFF, got %q", got)
	}
}

func TestTrustedProxyIgnoresHeadersFromUntrustedPeerEvenWithConfig(t *testing.T) {
	h := appmw.TrustedProxy([]string{"172.16.0.0/12"})(remoteAddrHandler())

	req := httptest.NewRequest(http.MethodGet, "/", nil)
	req.RemoteAddr = "192.168.1.50:1234"
	req.Header.Set("X-Forwarded-For", "203.0.113.9")
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)

	if got := rec.Body.String(); got != "192.168.1.50:1234" {
		t.Fatalf("cliente directo no debe poder falsificar la IP, got %q", got)
	}
}

func TestTrustedProxyUsesClientIPFromTrustedProxy(t *testing.T) {
	h := appmw.TrustedProxy([]string{"172.16.0.0/12"})(remoteAddrHandler())

	req := httptest.NewRequest(http.MethodGet, "/", nil)
	req.RemoteAddr = "172.18.0.1:5555"
	req.Header.Set("X-Forwarded-For", "203.0.113.9, 172.18.0.1")
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)

	if got := rec.Body.String(); got != "203.0.113.9:0" {
		t.Fatalf("desde proxy de confianza debe usar la IP del cliente, got %q", got)
	}
}

func TestTrustedProxyPrefersXRealIP(t *testing.T) {
	h := appmw.TrustedProxy([]string{"172.16.0.0/12"})(remoteAddrHandler())

	req := httptest.NewRequest(http.MethodGet, "/", nil)
	req.RemoteAddr = "172.18.0.1:5555"
	req.Header.Set("X-Real-IP", "198.51.100.7")
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)

	if got := rec.Body.String(); got != "198.51.100.7:0" {
		t.Fatalf("X-Real-IP de confianza debe ganar, got %q", got)
	}
}
