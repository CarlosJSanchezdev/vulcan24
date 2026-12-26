package config

import (
	"os"
	"strconv"
	"strings"
	"time"
)

type Config struct {
	AppEnv      string
	Port        string
	DatabaseURL string

	// Auth
	JWTSecret     string
	JWTTTLMinutes time.Duration
	BcryptRounds  int

	// Redis (denylist JWT compartida entre réplicas, S15). Vacío = en memoria.
	RedisAddr string

	// Rate limiting (paridad con Laravel: 300 rpm global, 5/min auth)
	RateLimitPerMinute     int
	AuthRateLimitPerMinute int

	// Proxies de confianza (CIDRs). Solo desde ellos se acepta X-Forwarded-For
	// / X-Real-IP. Vacío = no confiar en cabeceras (defecto seguro).
	TrustedProxies []string

	// Orígenes CORS explícitos (producción: https://roadassist.co).
	// Vacío = política de mismo host/localhost (dev y LAN).
	CORSAllowedOrigins []string

	// Externos
	FCMServerKey      string
	WompiPublicKey    string
	WompiPrivateKey   string
	WompiEventsSecret string
	WompiCurrency     string
	WompiSandbox      bool
	AppURL            string
}

func getEnv(key, def string) string {
	if v := os.Getenv(key); v != "" {
		return v
	}
	return def
}

func getEnvInt(key string, def int) int {
	if v := os.Getenv(key); v != "" {
		if n, err := strconv.Atoi(v); err == nil {
			return n
		}
	}
	return def
}

func getEnvBool(key string, def bool) bool {
	if v := os.Getenv(key); v != "" {
		if b, err := strconv.ParseBool(v); err == nil {
			return b
		}
	}
	return def
}

func splitCSV(s string) []string {
	out := make([]string, 0, 4)
	for _, part := range strings.Split(s, ",") {
		if part = strings.TrimSpace(part); part != "" {
			out = append(out, part)
		}
	}
	return out
}

func Load() *Config {
	return &Config{
		AppEnv:                 getEnv("APP_ENV", "local"),
		Port:                   getEnv("PORT", "8001"),
		DatabaseURL:            getEnv("DATABASE_URL", "host=postgres user=postgres password=secret dbname=roadassist port=5432 sslmode=disable"),
		JWTSecret:              os.Getenv("JWT_SECRET"),
		JWTTTLMinutes:          time.Duration(getEnvInt("JWT_TTL_MINUTES", 60)) * time.Minute,
		BcryptRounds:           getEnvInt("BCRYPT_ROUNDS", 12),
		RedisAddr:              os.Getenv("REDIS_ADDR"),
		RateLimitPerMinute:     getEnvInt("RATE_LIMIT_PER_MINUTE", 300),
		AuthRateLimitPerMinute: getEnvInt("AUTH_RATE_LIMIT_PER_MINUTE", 5),
		TrustedProxies:         splitCSV(os.Getenv("TRUSTED_PROXIES")),
		CORSAllowedOrigins:     splitCSV(os.Getenv("CORS_ALLOWED_ORIGINS")),
		FCMServerKey:           os.Getenv("FCM_SERVER_KEY"),
		WompiPublicKey:         os.Getenv("WOMPI_PUBLIC_KEY"),
		WompiPrivateKey:        os.Getenv("WOMPI_PRIVATE_KEY"),
		WompiEventsSecret:      os.Getenv("WOMPI_EVENTS_SECRET"),
		WompiCurrency:          getEnv("WOMPI_CURRENCY", "COP"),
		WompiSandbox:           getEnvBool("WOMPI_SANDBOX", true),
		AppURL:                 getEnv("APP_URL", "http://localhost:8001"),
	}
}
