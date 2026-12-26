package models

import "time"

// Vehicle replica la tabla `vehicles`. Formato JSON sale por dto (VehicleOut)
// para respetar el shape de VehicleResource.
type Vehicle struct {
	ID          int64  `gorm:"primaryKey" json:"id"`
	UserID      int64  `gorm:"column:user_id" json:"user_id"`
	Brand       string `gorm:"column:brand" json:"brand"`
	Model       string `gorm:"column:model" json:"model"`
	Year        int    `gorm:"column:year" json:"year"`
	Plate       string `gorm:"column:plate" json:"plate"`
	FuelType    string `gorm:"column:fuel_type" json:"fuel_type"`
	VehicleType string `gorm:"column:vehicle_type" json:"vehicle_type"`
	// F6: cilindraje (cc) y tipo de llanta; opcionales para no romper datos
	// existentes ni autos.
	EngineCC  *int      `gorm:"column:engine_cc" json:"engine_cc"`
	TireType  *string   `gorm:"column:tire_type" json:"tire_type"`
	CreatedAt time.Time `gorm:"column:created_at" json:"created_at"`
	UpdatedAt time.Time `gorm:"column:updated_at" json:"updated_at"`
	User      *User     `gorm:"foreignKey:UserID;references:ID" json:"-"`
}

func (Vehicle) TableName() string { return "vehicles" }
