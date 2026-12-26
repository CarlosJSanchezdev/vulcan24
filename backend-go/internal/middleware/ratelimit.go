package middleware

import (
	"encoding/json"
	"net/http"
	"sync"
	"time"

	"golang.org/x/time/rate"
)

type limiterEntry struct {
	limiter  *rate.Limiter
	lastSeen time.Time
}

// RateLimiter limita peticiones por clave a N por minuto.
// En fase 0 la clave es la IP; al integrar auth (fase 1) la clave será
// user_id con fallback a IP, paridad con Laravel: Limit::perMinute(300)
// ->by($request->user()?->id ?: $request->ip()).
func RateLimiter(perMinute int, keyFn func(*http.Request) string) func(http.Handler) http.Handler {
	var (
		mu       sync.Mutex
		limiters = make(map[string]*limiterEntry)
	)

	// Barrido periódico para no filtrar entradas de IPs efímeras.
	go func() {
		t := time.NewTicker(5 * time.Minute)
		defer t.Stop()
		for range t.C {
			mu.Lock()
			for k, e := range limiters {
				if time.Since(e.lastSeen) > 10*time.Minute {
					delete(limiters, k)
				}
			}
			mu.Unlock()
		}
	}()

	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			key := keyFn(r)
			mu.Lock()
			entry, ok := limiters[key]
			if !ok {
				// r.PerMinute -> rate por segundo con burst = perMinute
				entry = &limiterEntry{
					limiter: rate.NewLimiter(rate.Every(time.Minute/time.Duration(perMinute)), perMinute),
				}
				limiters[key] = entry
			}
			entry.lastSeen = time.Now()
			mu.Unlock()

			if !entry.limiter.Allow() {
				w.Header().Set("Content-Type", "application/json")
				w.Header().Set("Retry-After", "60")
				w.WriteHeader(http.StatusTooManyRequests)
				_ = json.NewEncoder(w).Encode(map[string]string{"message": "Too Many Attempts."})
				return
			}
			next.ServeHTTP(w, r)
		})
	}
}
