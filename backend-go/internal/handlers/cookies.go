package handlers

import (
	"net/http"
	"strings"
	"time"

	"github.com/roadassist/backend/internal/auth"
)

// setAuthCookie guarda el JWT en una cookie HttpOnly para el frontend web.
//
// S10 del informe de seguridad: en web el token deja de vivir en localStorage
// (robable con XSS) y pasa a una cookie HttpOnly que JavaScript no puede leer.
//
// SameSite=Lax: el frontend y la API son del mismo sitio (roadassist.co /
// api.roadassist.co; en dev, mismo host con otro puerto), así que la cookie
// viaja en las peticiones del mismo sitio, pero un POST cross-site no la envía
// (mitiga CSRF). Secure solo bajo HTTPS: en la LAN de desarrollo (HTTP) el
// navegador rechazaría una cookie Secure.
func setAuthCookie(w http.ResponseWriter, r *http.Request, token string, ttl time.Duration) {
	http.SetCookie(w, &http.Cookie{
		Name:     auth.CookieName,
		Value:    token,
		Path:     "/",
		MaxAge:   int(ttl.Seconds()),
		HttpOnly: true,
		Secure:   isHTTPS(r),
		SameSite: http.SameSiteLaxMode,
	})
}

// clearAuthCookie elimina la cookie en logout.
func clearAuthCookie(w http.ResponseWriter, r *http.Request) {
	http.SetCookie(w, &http.Cookie{
		Name:     auth.CookieName,
		Value:    "",
		Path:     "/",
		MaxAge:   -1,
		HttpOnly: true,
		Secure:   isHTTPS(r),
		SameSite: http.SameSiteLaxMode,
	})
}

// isHTTPS detecta TLS directo o detrás de nginx (X-Forwarded-Proto).
func isHTTPS(r *http.Request) bool {
	if r.TLS != nil {
		return true
	}
	return strings.EqualFold(r.Header.Get("X-Forwarded-Proto"), "https")
}
