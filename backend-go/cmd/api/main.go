package main

import (
	"context"
	"errors"
	"log/slog"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"

	"github.com/roadassist/backend/internal/auth"
	"github.com/roadassist/backend/internal/config"
	"github.com/roadassist/backend/internal/database"
	"github.com/roadassist/backend/internal/server"
	"github.com/roadassist/backend/internal/services"
)

func main() {
	logger := slog.New(slog.NewJSONHandler(os.Stdout, nil))
	slog.SetDefault(logger)

	cfg := config.Load()

	if cfg.JWTSecret == "" {
		if cfg.AppEnv == "production" {
			logger.Error("JWT_SECRET vacío: emitir tokens de producción es imposible")
			os.Exit(1)
		}
		// Paridad con el entrypoint de Laravel que genera claves de desarrollo.
		logger.Warn("JWT_SECRET vacío: usando secreto de desarrollo (solo no producción)")
		cfg.JWTSecret = "dev-insecure-secret"
	}

	db, err := database.Connect(cfg.DatabaseURL)
	if err != nil {
		logger.Error("conexión a base de datos fallida", slog.String("error", err.Error()))
		os.Exit(1)
	}
	if err := database.Ping(db); err != nil {
		logger.Error("ping a base de datos fallido", slog.String("error", err.Error()))
		os.Exit(1)
	}
	logger.Info("base de datos conectada")

	// Denylist de logout: Redis si REDIS_ADDR está configurado (varias
	// réplicas), en memoria si no (una réplica). S15 del informe.
	var deny auth.Revoker
	if cfg.RedisAddr != "" {
		deny = auth.NewRedisDenylist(cfg.RedisAddr)
		logger.Info("denylist JWT en Redis", slog.String("addr", cfg.RedisAddr))
	} else {
		deny = auth.NewDenylist()
		logger.Info("denylist JWT en memoria (REDIS_ADDR vacío)")
	}
	jm := auth.NewManager(cfg.JWTSecret, cfg.JWTTTLMinutes, deny)

	calc := services.NewRateCalculator()
	r := server.New(cfg, db, jm, calc)

	srv := &http.Server{
		Addr:              ":" + cfg.Port,
		Handler:           r,
		ReadHeaderTimeout: 10 * time.Second,
		ReadTimeout:       30 * time.Second,
		WriteTimeout:      60 * time.Second,
		IdleTimeout:       120 * time.Second,
	}

	go func() {
		logger.Info("servidor escuchando", slog.String("addr", srv.Addr), slog.String("env", cfg.AppEnv))
		if err := srv.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
			logger.Error("servidor terminó inesperadamente", slog.String("error", err.Error()))
			os.Exit(1)
		}
	}()

	stop := make(chan os.Signal, 1)
	signal.Notify(stop, syscall.SIGINT, syscall.SIGTERM)
	<-stop

	logger.Info("apagando servidor (graceful)")
	ctx, cancel := context.WithTimeout(context.Background(), 15*time.Second)
	defer cancel()
	if err := srv.Shutdown(ctx); err != nil {
		logger.Error("apagado con error", slog.String("error", err.Error()))
	}
}
