package middleware

import (
	"context"
	"net/http"
	"strconv"
	"strings"

	"gorm.io/gorm"

	"github.com/roadassist/backend/internal/auth"
	"github.com/roadassist/backend/internal/httpx"
	"github.com/roadassist/backend/internal/models"
)

type ctxKey int

const (
	ctxUser ctxKey = iota
	ctxToken
)

// Authenticate resuelve Authorization: Bearer <jwt> → usuario de DB.
// El usuario (y su rol) vienen de la base de datos, no del claim JWT:
// el claim queda obsoleto si un admin cambia el rol; paridad con Laravel
// (auth()->user() consulta la DB).
func Authenticate(jm *auth.Manager, db *gorm.DB) func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			http401 := func() {
				httpx.Unauthenticated(w) // {"message": "Unauthenticated."} — paridad Laravel
			}

			// Primero Bearer (nativo); si no, cookie HttpOnly (frontend web, S10).
			var tokenStr string
			if raw := r.Header.Get("Authorization"); strings.HasPrefix(raw, "Bearer ") {
				tokenStr = strings.TrimPrefix(raw, "Bearer ")
			}
			if tokenStr == "" {
				if c, err := r.Cookie(auth.CookieName); err == nil {
					tokenStr = c.Value
				}
			}
			if tokenStr == "" {
				http401()
				return
			}

			claims, err := jm.Parse(tokenStr)
			if err != nil {
				http401()
				return
			}

			userID, cerr := strconv.ParseInt(claims.Subject, 10, 64)
			if cerr != nil {
				http401()
				return
			}

			var user models.User
			if err := db.Preload("Technician").First(&user, userID).Error; err != nil {
				http401()
				return
			}

			ctx := context.WithValue(r.Context(), ctxUser, &user)
			ctx = context.WithValue(ctx, ctxToken, tokenStr)
			next.ServeHTTP(w, r.WithContext(ctx))
		})
	}
}

// UserFromCtx devuelve el usuario autenticado de la request, o nil.
func UserFromCtx(r *http.Request) *models.User {
	if u, ok := r.Context().Value(ctxUser).(*models.User); ok {
		return u
	}
	return nil
}

// TokenFromCtx devuelve el JWT crudo (logout/refresh lo necesitan).
func TokenFromCtx(r *http.Request) string {
	if t, ok := r.Context().Value(ctxToken).(string); ok {
		return t
	}
	return ""
}
