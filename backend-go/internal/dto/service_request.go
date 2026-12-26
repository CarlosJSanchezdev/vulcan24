package dto

import (
	"time"

	"github.com/roadassist/backend/internal/models"
)

// ISO ya definido en resources.go. Helpers de relación embebida.

type UserRefOut struct {
	ID        int64   `json:"id"`
	Name      string  `json:"name"`
	Email     string  `json:"email"`
	Phone     *string `json:"phone"`
	Role      string  `json:"role"`
	Photo     *string `json:"photo"`
	Address   *string `json:"address"`
	Document  *string `json:"document"`
	CreatedAt string  `json:"created_at"`
}

func UserResource(u *models.User) UserRefOut {
	return UserRefOut{
		ID:        u.ID,
		Name:      u.Name,
		Email:     u.Email,
		Phone:     u.Phone,
		Role:      u.Role,
		Photo:     u.Photo,
		Address:   u.Address,
		Document:  u.Document,
		CreatedAt: ISO(u.CreatedAt),
	}
}

type TechnicianResOut struct {
	ID           int64       `json:"id"`
	UserID       int64       `json:"user_id"`
	Specialty    *string     `json:"specialty"`
	Availability bool        `json:"availability"`
	Latitude     *string     `json:"latitude"`
	Longitude    *string     `json:"longitude"`
	Rating       string      `json:"rating"`
	User         *UserRefOut `json:"user,omitempty"`
	CreatedAt    string      `json:"created_at"`
}

// TechnicianResource — paridad: user solo cuando load('user').
func TechnicianResource(t *models.Technician) TechnicianResOut {
	out := TechnicianResOut{
		ID:           t.ID,
		UserID:       t.UserID,
		Specialty:    t.Specialty,
		Availability: t.Availability,
		Latitude:     DecimalPtr(t.Latitude, 8),
		Longitude:    DecimalPtr(t.Longitude, 8),
		Rating:       Decimal(t.Rating, 2),
		CreatedAt:    ISO(t.CreatedAt),
	}
	if t.User != nil {
		u := UserResource(t.User)
		out.User = &u
	}
	return out
}

func TechnicianResources(ts []models.Technician) []TechnicianResOut {
	out := make([]TechnicianResOut, 0, len(ts))
	for i := range ts {
		out = append(out, TechnicianResource(&ts[i]))
	}
	return out
}

// PaymentOut / EvidenceOut — paridad payments/evidences.
type PaymentOut struct {
	ID               int64   `json:"id"`
	ServiceRequestID int64   `json:"service_request_id"`
	Method           string  `json:"method"`
	Amount           string  `json:"amount"`
	Status           string  `json:"status"`
	TransactionID    *string `json:"transaction_id"`
	PaymentLink      *string `json:"payment_link"`
	PaymentGateway   string  `json:"payment_gateway"`
	CreatedAt        string  `json:"created_at"`
}

func PaymentResource(p *models.Payment) PaymentOut {
	return PaymentOut{
		ID:               p.ID,
		ServiceRequestID: p.ServiceRequestID,
		Method:           p.Method,
		Amount:           Decimal(p.Amount, 2),
		Status:           p.Status,
		TransactionID:    p.TransactionID,
		PaymentLink:      p.PaymentLink,
		PaymentGateway:   p.PaymentGateway,
		CreatedAt:        ISO(p.CreatedAt),
	}
}

// RatingOut — paridad RatingResource.
type RatingOut struct {
	ID               int64   `json:"id"`
	ServiceRequestID int64   `json:"service_request_id"`
	Score            int     `json:"score"`
	Comment          *string `json:"comment"`
	CreatedAt        string  `json:"created_at"`
}

func RatingResource(rt *models.Rating) RatingOut {
	return RatingOut{
		ID:               rt.ID,
		ServiceRequestID: rt.ServiceRequestID,
		Score:            rt.Score,
		Comment:          rt.Comment,
		CreatedAt:        ISO(rt.CreatedAt),
	}
}

type EvidenceOut struct {
	ID        int64   `json:"id"`
	Type      string  `json:"type"`
	FilePath  string  `json:"file_path"`
	Notes     *string `json:"notes"`
	CreatedAt string  `json:"created_at"`
}

func EvidenceResources(es []models.Evidence) []EvidenceOut {
	out := make([]EvidenceOut, 0, len(es))
	for i := range es {
		e := es[i]
		out = append(out, EvidenceOut{
			ID:        e.ID,
			Type:      e.Type,
			FilePath:  e.FilePath,
			Notes:     e.Notes,
			CreatedAt: ISO(e.CreatedAt),
		})
	}
	return out
}

// ServiceRequestResourceBuilder serializa un modelo teniendo en cuenta el
// whenLoaded de Laravel: clave solo presente si la relación fue cargada
// explícitamente. (Laravel elimina la key con MissingValue.)
type ServiceRequestResourceBuilder struct {
	Item models.ServiceRequest
}

// Build produce map[string]any — el marshal por map conserva determinismo
// del orden (encoding/json genera keys alfabéticas de map; Laravel orden
// explícito; el orden distinto es benigno para el cliente Flutter).
func (b *ServiceRequestResourceBuilder) Build() map[string]any {
	m := map[string]any{
		"id":            b.Item.ID,
		"user_id":       b.Item.UserID,
		"vehicle_id":    b.Item.VehicleID,
		"service_id":    b.Item.ServiceID,
		"technician_id": nullableID(b.Item.TechnicianID),
		"latitude":      Decimal(b.Item.Latitude, 8),
		"longitude":     Decimal(b.Item.Longitude, 8),
		"status":        b.Item.Status,
		"notes":         b.Item.Notes,
		"total_price":   DecimalPtr(b.Item.TotalPrice, 2),
		"scheduled_at":  nullableTime(b.Item.ScheduledAt),
		"finished_at":   nullableTime(b.Item.FinishedAt),
		"created_at":    ISO(b.Item.CreatedAt),
	}

	if b.Item.WasLoaded("vehicle") && b.Item.Vehicle != nil {
		v := VehicleResource(b.Item.Vehicle)
		m["vehicle"] = v
	}
	if b.Item.WasLoaded("service") && b.Item.Service != nil {
		s := ServiceResource(b.Item.Service)
		m["service"] = s
	}
	if b.Item.WasLoaded("technician") {
		if b.Item.Technician != nil && b.Item.Technician.ID != 0 {
			m["technician"] = TechnicianResource(b.Item.Technician)
		} else {
			m["technician"] = nil // requested -> null
		}
	}
	if b.Item.WasLoaded("user") && b.Item.User != nil {
		m["user"] = UserResource(b.Item.User)
	}
	if b.Item.WasLoaded("evidences") {
		// Laravel EvidenceResource::collection([]) → []; inicializar slice vacía.
		m["evidences"] = EvidenceResources(b.Item.Evidences)
	}
	if b.Item.WasLoaded("payment") {
		if b.Item.Payment != nil && b.Item.Payment.ID != 0 {
			m["payment"] = PaymentResource(b.Item.Payment)
		} else {
			m["payment"] = nil
		}
	}

	return m
}

func nullableID(v *int64) any {
	if v == nil {
		return nil
	}
	return *v
}

func nullableFloat(v *float64) any {
	if v == nil {
		return nil
	}
	return *v
}

func nullableTime(v *time.Time) any {
	if v == nil {
		return nil
	}
	return ISO(*v)
}
