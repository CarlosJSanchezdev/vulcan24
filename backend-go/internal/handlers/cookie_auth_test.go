package handlers_test

import (
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/roadassist/backend/internal/auth"
	"github.com/roadassist/backend/internal/models"
	"github.com/roadassist/backend/internal/server"
	"github.com/roadassist/backend/internal/services"
)

// cookieFrom devuelve el Set-Cookie de la cookie de auth (o "").
func cookieFrom(rec *httptest.ResponseRecorder) string {
	for _, line := range rec.Result().Header.Values("Set-Cookie") {
		if strings.HasPrefix(line, auth.CookieName+"=") {
			return line
		}
	}
	return ""
}

func cookieValue(rec *httptest.ResponseRecorder) string {
	line := cookieFrom(rec)
	if line == "" {
		return ""
	}
	v := strings.TrimPrefix(line, auth.CookieName+"=")
	if i := strings.IndexByte(v, ';'); i >= 0 {
		v = v[:i]
	}
	return v
}

// S10: el login deja el JWT en una cookie HttpOnly (no accesible por JS).
func TestLoginSetsHttpOnlyCookie(t *testing.T) {
	db, h := newRouter(t)
	seedUser(t, db, "Cookie User", "cookie@example.com", models.RoleClient)

	rec := doJSON(t, h, http.MethodPost, "/api/auth/login", map[string]any{
		"email": "cookie@example.com", "password": "password",
	}, "")

	if rec.Code != http.StatusOK {
		t.Fatalf("login esperaba 200, got %d: %s", rec.Code, rec.Body.String())
	}
	line := cookieFrom(rec)
	if line == "" {
		t.Fatalf("login no setea %s: %v", auth.CookieName, rec.Result().Header.Values("Set-Cookie"))
	}
	if !strings.Contains(line, "HttpOnly") {
		t.Fatalf("cookie debe ser HttpOnly: %q", line)
	}
	if !strings.Contains(line, "SameSite=Lax") {
		t.Fatalf("cookie debe ser SameSite=Lax: %q", line)
	}
	if !strings.Contains(line, "Path=/") {
		t.Fatalf("cookie debe tener Path=/: %q", line)
	}
}

// S10: /auth/me acepta la cookie (sin cabecera Authorization) → el frontend web
// no necesita guardar el token en localStorage.
func TestMeAcceptsCookieOnly(t *testing.T) {
	db, h := newRouter(t)
	seedUser(t, db, "Cookie Me", "cookieme@example.com", models.RoleClient)

	login := doJSON(t, h, http.MethodPost, "/api/auth/login", map[string]any{
		"email": "cookieme@example.com", "password": "password",
	}, "")
	token := cookieValue(login)
	if token == "" {
		t.Fatal("sin cookie tras login")
	}

	req := httptest.NewRequest(http.MethodGet, "/api/auth/me", nil)
	req.Header.Set("Cookie", auth.CookieName+"="+token)
	req.Header.Set("Accept", "application/json")
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)

	if rec.Code != http.StatusOK {
		t.Fatalf("/auth/me con cookie esperaba 200, got %d: %s", rec.Code, rec.Body.String())
	}
}

// S10: logout limpia la cookie y revoca el token (denylist).
func TestLogoutClearsCookieAndRevokes(t *testing.T) {
	db := testDB(t)
	cfg := testConfig()
	jm := auth.NewManager(cfg.JWTSecret, cfg.JWTTTLMinutes, auth.NewDenylist())
	h := server.New(cfg, db, jm, services.NewRateCalculator())
	seedUser(t, db, "Cookie Out", "cookieout@example.com", models.RoleClient)

	login := doJSON(t, h, http.MethodPost, "/api/auth/login", map[string]any{
		"email": "cookieout@example.com", "password": "password",
	}, "")
	token := cookieValue(login)
	if token == "" {
		t.Fatal("sin cookie tras login")
	}

	// Logout con la cookie: debe limpiarla.
	logoutReq := httptest.NewRequest(http.MethodPost, "/api/auth/logout", nil)
	logoutReq.Header.Set("Cookie", auth.CookieName+"="+token)
	logoutRec := httptest.NewRecorder()
	h.ServeHTTP(logoutRec, logoutReq)
	if logoutRec.Code != http.StatusOK {
		t.Fatalf("logout esperaba 200, got %d", logoutRec.Code)
	}
	cleared := cookieFrom(logoutRec)
	if !strings.Contains(cleared, "Max-Age=0") && !strings.Contains(cleared, "Max-Age=-1") {
		t.Fatalf("logout debe expirar la cookie: %q", cleared)
	}

	// El token revocado ya no sirve por cookie.
	meReq := httptest.NewRequest(http.MethodGet, "/api/auth/me", nil)
	meReq.Header.Set("Cookie", auth.CookieName+"="+token)
	meRec := httptest.NewRecorder()
	h.ServeHTTP(meRec, meReq)
	if meRec.Code != http.StatusUnauthorized {
		t.Fatalf("token revocado esperaba 401, got %d", meRec.Code)
	}
}
