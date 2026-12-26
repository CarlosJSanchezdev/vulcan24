package models

import "time"

// ServiceRequest replica la tabla `service_requests` y la máquina de estados.
const (
	StatusPending    = "pending"
	StatusAssigned   = "assigned"
	StatusOnWay      = "on_way"
	StatusOnSite     = "on_site"
	StatusInProgress = "in_progress"
	StatusFinished   = "finished"
	StatusCancelled  = "cancelled"
)

// TechnicianStatuses — estados que un técnico puede enviar en update
// (ServiceRequestController::$allowedStatuses).
func TechnicianStatuses() []string {
	return []string{
		StatusOnWay,
		StatusOnSite,
		StatusInProgress,
		StatusFinished,
	}
}

func ValidStatuses() []string {
	return []string{
		StatusPending, StatusAssigned, StatusOnWay, StatusOnSite,
		StatusInProgress, StatusFinished, StatusCancelled,
	}
}

type ServiceRequest struct {
	ID           int64      `gorm:"primaryKey" json:"id"`
	UserID       int64      `gorm:"column:user_id" json:"user_id"`
	VehicleID    int64      `gorm:"column:vehicle_id" json:"vehicle_id"`
	ServiceID    int64      `gorm:"column:service_id" json:"service_id"`
	TechnicianID *int64     `gorm:"column:technician_id" json:"technician_id"`
	Latitude     float64    `gorm:"column:latitude" json:"latitude"`
	Longitude    float64    `gorm:"column:longitude" json:"longitude"`
	Status       string     `gorm:"column:status" json:"status"`
	Notes        *string    `gorm:"column:notes" json:"notes"`
	TotalPrice   *float64   `gorm:"column:total_price" json:"total_price"`
	ScheduledAt  *time.Time `gorm:"column:scheduled_at" json:"scheduled_at"`
	FinishedAt   *time.Time `gorm:"column:finished_at" json:"finished_at"`

	CreatedAt time.Time `gorm:"column:created_at" json:"created_at"`
	UpdatedAt time.Time `gorm:"column:updated_at" json:"updated_at"`

	User       *User       `gorm:"foreignKey:UserID;references:ID" json:"-"`
	Vehicle    *Vehicle    `gorm:"foreignKey:VehicleID;references:ID" json:"-"`
	Service    *Service    `gorm:"foreignKey:ServiceID;references:ID" json:"-"`
	Technician *Technician `gorm:"foreignKey:TechnicianID;references:ID" json:"-"`
	Payment    *Payment    `gorm:"foreignKey:ServiceRequestID;references:ID" json:"-"`
	Evidences  []Evidence  `gorm:"foreignKey:ServiceRequestID;references:ID" json:"-"`
	Ratings    []Rating    `gorm:"foreignKey:ServiceRequestID;references:ID" json:"-"`

	// loaded marca relaciones ya precargadas (paridad whenLoaded de Resources).
	loaded map[string]bool
}

func (ServiceRequest) TableName() string { return "service_requests" }

// WasLoaded indica si la relación fue eager-loaded. Paridad de
// $this->whenLoaded('relation').
func (sr *ServiceRequest) WasLoaded(name string) bool { return sr.loaded[name] }

// MarkLoaded registra relaciones precargadas.
func (sr *ServiceRequest) MarkLoaded(names ...string) {
	if sr.loaded == nil {
		sr.loaded = make(map[string]bool, len(names))
	}
	for _, n := range names {
		sr.loaded[n] = true
	}
}
