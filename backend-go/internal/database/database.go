package database

import (
	"fmt"
	"time"

	"gorm.io/driver/postgres"
	"gorm.io/gorm"
	"gorm.io/gorm/logger"
)

// Connect abre la conexión con el pool configurado.
//
// Nota de decisión de diseño: NO se usa AutoMigrate (decisión de plan:
// la BD `roadassist` es compartida con Laravel durante la paridad y el
// esquema solo puede cambiar vía migraciones SQL explícitas en migrations/).
func Connect(dsn string) (*gorm.DB, error) {
	var db *gorm.DB
	var err error

	// Postgres puede estar "starting up" (57P03) si el contenedor compite con el
	// nuestro; el healthcheck de compose ayuda pero no siempre alcanza. Reintentos
	// con backoff corto para robustez de arranque.
	for intento := 0; intento < 10; intento++ {
		db, err = gorm.Open(postgres.Open(dsn), &gorm.Config{
			Logger:  logger.Default.LogMode(logger.Warn),
			NowFunc: func() time.Time { return time.Now().UTC() },
		})
		if err == nil {
			break
		}
		if intento == 9 {
			return nil, fmt.Errorf("abriendo postgres (tras 10 intentos): %w", err)
		}
		time.Sleep(2 * time.Second)
	}

	sqlDB, err := db.DB()
	if err != nil {
		return nil, fmt.Errorf("obteniendo *sql.DB: %w", err)
	}
	// Pool conservador para el MVP; se ajustará bajo carga real.
	sqlDB.SetMaxOpenConns(25)
	sqlDB.SetMaxIdleConns(10)
	sqlDB.SetConnMaxLifetime(30 * time.Minute)

	return db, nil
}

func Ping(db *gorm.DB) error {
	sqlDB, err := db.DB()
	if err != nil {
		return err
	}
	return sqlDB.Ping()
}
