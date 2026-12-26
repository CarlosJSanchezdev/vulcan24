package middleware

import (
	"net/http"

	"github.com/roadassist/backend/internal/httpx"
)

// Roles restringe el acceso a usuarios cuyo rol esté en la lista.
// Confía en el rol resuelto por Authenticate (lee la DB, no el claim JWT).
// Paridad con CheckRole: respuesta `{"error": "Unauthorized"}` 403.
func Roles(roles ...string) func(http.Handler) http.Handler {
	allowed := make(map[string]struct{}, len(roles))
	for _, r := range roles {
		allowed[r] = struct{}{}
	}

	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			user := UserFromCtx(r)
			if user == nil {
				httpx.Unauthenticated(w)
				return
			}
			if _, ok := allowed[user.Role]; !ok {
				httpx.Error(w, http.StatusForbidden, "Unauthorized")
				return
			}
			next.ServeHTTP(w, r)
		})
	}
}
