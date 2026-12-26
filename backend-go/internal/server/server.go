package server

import (
	"net"
	"net/http"
	"net/url"
	"strings"

	"github.com/go-chi/chi/v5"
	"github.com/go-chi/chi/v5/middleware"
	"github.com/rs/cors"
	"gorm.io/gorm"

	"github.com/roadassist/backend/internal/auth"
	"github.com/roadassist/backend/internal/config"
	"github.com/roadassist/backend/internal/handlers"
	appmw "github.com/roadassist/backend/internal/middleware"
	"github.com/roadassist/backend/internal/models"
	"github.com/roadassist/backend/internal/services"
)

// New ensambla el router completo. Dependencias explícitas en la firma:
// ningún singleton global (paquete init) — paridad conceptual con el
// contenedor de Laravel.
func New(
	cfg *config.Config,
	db *gorm.DB,
	jm *auth.Manager,
	calc *services.RateCalculator,
) *chi.Mux {
	authH := handlers.NewAuthHandler(db, jm, cfg.BcryptRounds)
	vehicleH := handlers.NewVehicleHandler(db)
	serviceH := handlers.NewServiceHandler(db)
	rateH := handlers.NewRateHandler(db, calc)
	assignment := services.NewTechnicianAssignment(db)
	notifier := services.NewFCMNotifier(db, cfg.FCMServerKey)
	serviceReqH := handlers.NewServiceRequestHandler(db, assignment, notifier)
	techH := handlers.NewTechnicianHandler(db)
	wompiSvc := services.NewWompiService(
		cfg.WompiPublicKey, cfg.WompiPrivateKey, cfg.WompiEventsSecret,
		cfg.WompiCurrency, cfg.AppURL, cfg.WompiSandbox)
	paymentH := handlers.NewPaymentHandler(db, wompiSvc)
	ratingH := handlers.NewRatingHandler(db)
	userH := handlers.NewUserHandler(db)
	contactH := handlers.NewEmergencyContactHandler(db)
	sosH := handlers.NewSOSHandler(db)

	r := chi.NewRouter()

	r.Use(middleware.RequestID)
	r.Use(appmw.SecurityHeaders)
	// En lugar de chi middleware.RealIP (que confiaba en X-Forwarded-For de
	// cualquier origen): solo se aceptan cabeceras de proxy desde las CIDRs
	// configuradas en TRUSTED_PROXIES (S5).
	r.Use(appmw.TrustedProxy(cfg.TrustedProxies))
	r.Use(middleware.Recoverer)
	r.Use(middleware.Logger)
	r.Use(appmw.Compress)
	r.Use(cors.New(cors.Options{
		AllowedMethods: []string{"GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"},
		// `*` en headers: rs/cors v1.11.1 exige orden lexicográfico si se listan
		// explícitamente; con comodín se deja de depender del orden.
		AllowedHeaders: []string{"*"},
		// Orígenes: lista explícita (CORS_ALLOWED_ORIGINS, producción) o mismo
		// host/localhost (dev y LAN). Un tercero como evil.example se rechaza (S8).
		AllowOriginVaryRequestFunc: func(r *http.Request, origin string) (bool, []string) {
			return originAllowed(r, origin, cfg.CORSAllowedOrigins), nil
		},
		// Necesario para que el navegador envíe la cookie HttpOnly (S10).
		AllowCredentials: true,
		MaxAge:           300,
	}).Handler)

	r.Get("/up", func(w http.ResponseWriter, _ *http.Request) {
		// Paridad health-check Laravel GET /up.
		w.WriteHeader(http.StatusOK)
		_, _ = w.Write([]byte("ok"))
	})

	r.Route("/api", func(api chi.Router) {
		// Rate limit global: paridad RateLimiter::for('api') 300/min por user/IP.
		api.Use(appmw.RateLimiter(cfg.RateLimitPerMinute, appmw.ClientKeyIP))

		api.Get("/health", func(w http.ResponseWriter, _ *http.Request) {
			// Solo el estado: sin nombre de servicio ni timestamp (S13).
			w.Header().Set("Content-Type", "application/json")
			_, _ = w.Write([]byte(`{"status":"ok"}`))
		})

		// ---------- /auth ----------
		api.Route("/auth", func(auth chi.Router) {
			// throttle:5,1 (login/register) y throttle:3,1 (forgot-password)
			registerLimiter := appmw.RateLimiter(cfg.AuthRateLimitPerMinute, appmw.ClientKeyIP)
			auth.With(registerLimiter).Post("/register", authH.Register)
			auth.With(registerLimiter).Post("/login", authH.Login)

			auth.With(appmw.RateLimiter(3, appmw.ClientKeyIP)).Post("/forgot-password", authH.ForgotPassword)

			auth.Route("/", func(authed chi.Router) {
				// Paridad `auth:api`: 401 {"message":"Unauthenticated."}.
				authed.Use(appmw.Authenticate(jm, db))

				authed.Post("/logout", authH.Logout(jm))
				authed.Post("/refresh", authH.Refresh(jm))
				authed.Get("/me", authH.Me)
				// F6: perfil editable (nombre, teléfono, moto principal y
				// contraseña con current_password).
				authed.Put("/me", authH.UpdateMe)
				authed.Patch("/me", authH.UpdateMe)
			})
		})

		// ---------- Grupo autenticado (paridad middleware('auth:api')) ----------
		api.Group(func(authed chi.Router) {
			authed.Use(appmw.Authenticate(jm, db))

			// Vehículos: apiResource completo (owner-based).
			authed.Route("/vehicles", func(v chi.Router) {
				v.Get("/", vehicleH.Index)
				v.Post("/", vehicleH.Store)
				v.Get("/{vehicle}", vehicleH.Show)
				v.Put("/{vehicle}", vehicleH.Update)
				v.Patch("/{vehicle}", vehicleH.Update)
				v.Delete("/{vehicle}", vehicleH.Destroy)
			})

			// Servicios: lectura para todos (show/index), mutación admin
			// (paridad ServiceController: show sin role check).
			authed.Route("/services", func(sv chi.Router) {
				sv.With(appmw.Roles(models.RoleAdmin)).Post("/", serviceH.Store)
				sv.Get("/", serviceH.Index)
				sv.Get("/{service}", serviceH.Show)

				sv.With(appmw.Roles(models.RoleAdmin)).Group(func(svAdmin chi.Router) {
					svAdmin.Put("/{service}", serviceH.Update)
					svAdmin.Patch("/{service}", serviceH.Update)
					svAdmin.Delete("/{service}", serviceH.Destroy)
				})
			})

			// Tarifas: solo admin (role:admin) + calculate (paridad RateController).
			authed.Route("/rates", func(rt chi.Router) {
				rt.Use(appmw.Roles(models.RoleAdmin))
				rt.Get("/", rateH.Index)
				rt.Post("/", rateH.Store)
				rt.Get("/{rate}", rateH.Show)
				rt.Put("/{rate}", rateH.Update)
				rt.Patch("/{rate}", rateH.Update)
				rt.Delete("/{rate}", rateH.Destroy)
				rt.Post("/calculate", rateH.Calculate)
			})

			// Service requests: apiResource + accept (paridad routes/api.php;
			// authorize/destroy con checks en el handler, NO middleware).
			authed.Route("/requests", func(sr chi.Router) {
				sr.Get("/", serviceReqH.Index)
				sr.Post("/", serviceReqH.Store)
				sr.Get("/{id}", serviceReqH.Show)
				sr.Put("/{id}", serviceReqH.Update)
				sr.Patch("/{id}", serviceReqH.Update)
				sr.Delete("/{id}", serviceReqH.Destroy)
				sr.Post("/{id}/accept", serviceReqH.Accept)
				sr.Post("/{id}/evidences", serviceReqH.StoreEvidence)
			})

			// Technicians: index/nearby/show/location/status (owner-check en handler).
			authed.Route("/technicians", func(t chi.Router) {
				t.Get("/", techH.Index)
				t.Get("/nearby", techH.Nearby) // chi: literal gana sobre /{id}
				t.Get("/{id}", techH.Show)
				t.Put("/{id}/location", techH.UpdateLocation)
				t.Put("/{id}/status", techH.UpdateStatus)
			})

			// Pagos autenticados (callback es público abajo: paridad routes).
			authed.Route("/payments", func(p chi.Router) {
				p.Post("/", paymentH.Store)
				p.Get("/{id}", paymentH.Show)
			})

			// Calificaciones: solo POST auth (recalcula avg del técnico).
			authed.Post("/ratings", ratingH.Store)

			// FCM token (Fase 5 implementa el servicio; el endpoint ya existe).
			authed.Post("/fcm/update-token", authH.UpdateFCMToken)

			// F6: contactos de emergencia (Moto SOS) — solo los propios.
			authed.Route("/emergency-contacts", func(c chi.Router) {
				c.Get("/", contactH.Index)
				c.Post("/", contactH.Store)
				c.Put("/{id}", contactH.Update)
				c.Patch("/{id}", contactH.Update)
				c.Delete("/{id}", contactH.Destroy)
			})

			// F6: Moto SOS — una alerta activa por usuario.
			authed.Route("/sos", func(s chi.Router) {
				s.Post("/", sosH.Create)
				s.Get("/active", sosH.Active)
				s.Post("/{id}/resolve", sosH.Resolve)
			})

			// Users: solo admin (paridad role:admin).
			authed.Route("/users", func(u chi.Router) {
				u.Use(appmw.Roles(models.RoleAdmin))
				u.Get("/", userH.Index)
				u.Put("/{id}/role", userH.UpdateRole)
			})
		})

		// Callback público de Wompi (paridad: sin middleware).
		api.Post("/payments/callback", paymentH.Callback)
	})

	return r
}

// originAllowed decide si un origen puede consumir la API. Acepta la lista
// explícita (CORS_ALLOWED_ORIGINS), localhost/127.0.0.1 y el mismo host de la
// petición (dev en LAN: 192.168.1.8:8080 → 192.168.1.8:8001). Un tercero como
// evil.example se rechaza (S8).
func originAllowed(r *http.Request, origin string, allowed []string) bool {
	if origin == "" {
		return false
	}
	for _, a := range allowed {
		if a == "*" || strings.EqualFold(strings.TrimSpace(a), origin) {
			return true
		}
	}

	u, err := url.Parse(origin)
	if err != nil || u.Hostname() == "" {
		return false
	}
	host := strings.ToLower(u.Hostname())
	if host == "localhost" || host == "127.0.0.1" || host == "::1" {
		return true
	}

	reqHost := r.Host
	if h, _, err := net.SplitHostPort(reqHost); err == nil {
		reqHost = h
	}
	return strings.EqualFold(host, strings.Trim(reqHost, "[]"))
}
