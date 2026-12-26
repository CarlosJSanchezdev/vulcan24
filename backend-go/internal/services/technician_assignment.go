package services

import (
	"context"

	"gorm.io/gorm"

	"github.com/roadassist/backend/internal/models"
)

// TechnicianAssignmentService — paridad con App\Services\TechnicianAssignmentService.
// assignNearestTechnician NO se porta: el fluxo actual quitó la auto-asignación
// (Sprint 8) y el técnico acepta por POST /requests/{id}/accept.
type TechnicianAssignment struct {
	db *gorm.DB
}

func NewTechnicianAssignment(db *gorm.DB) *TechnicianAssignment {
	return &TechnicianAssignment{db: db}
}

// ReleaseTechnician marca availability=true. Paridad releaseTechnician(): se
// invoca al llegar a finished.
func (s *TechnicianAssignment) ReleaseTechnician(technicianID int64) error {
	return s.db.WithContext(context.Background()).Model(&models.Technician{}).
		Where("id = ?", technicianID).
		Update("availability", true).Error
}
