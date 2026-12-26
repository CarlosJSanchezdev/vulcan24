package middleware

import "net/http"

// SecurityHeaders añade cabeceras de seguridad a todas las respuestas.
//
// La CSP es estricta y sin `unsafe-*` porque este backend solo sirve JSON
// (el frontend lo sirve nginx con su propia CSP). S7 del informe de seguridad.
func SecurityHeaders(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		h := w.Header()
		h.Set("X-Content-Type-Options", "nosniff")
		h.Set("X-Frame-Options", "DENY")
		h.Set("Referrer-Policy", "strict-origin-when-cross-origin")
		h.Set("Permissions-Policy", "geolocation=(self), camera=(self), microphone=()")
		// Los navegadores ignoran HSTS sobre HTTP; se aplica cuando haya TLS.
		h.Set("Strict-Transport-Security", "max-age=31536000; includeSubDomains")
		h.Set("Content-Security-Policy", "default-src 'none'; frame-ancestors 'none'")
		next.ServeHTTP(w, r)
	})
}
