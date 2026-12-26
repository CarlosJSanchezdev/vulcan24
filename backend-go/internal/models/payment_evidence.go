package models

import "time"

// Payment replica la tabla `payments`.
const (
	MethodPSE        = "pse"
	MethodDebitCard  = "debit_card"
	MethodCreditCard = "credit_card"
	MethodNequi      = "nequi"
	MethodDaviplata  = "daviplata"
	MethodCash       = "cash"

	PaymentPending   = "pending"
	PaymentCompleted = "completed"
	PaymentFailed    = "failed"
	PaymentRefunded  = "refunded"
)

type Payment struct {
	ID               int64   `gorm:"primaryKey" json:"id"`
	ServiceRequestID int64   `gorm:"column:service_request_id" json:"service_request_id"`
	Method           string  `gorm:"column:method" json:"method"`
	Amount           float64 `gorm:"column:amount" json:"amount"`
	Status           string  `gorm:"column:status" json:"status"`
	TransactionID    *string `gorm:"column:transaction_id" json:"transaction_id"`
	PaymentGateway   string  `gorm:"column:payment_gateway" json:"payment_gateway"`
	PaymentLink      *string `gorm:"column:payment_link" json:"payment_link"`

	CreatedAt time.Time `gorm:"column:created_at" json:"created_at"`
	UpdatedAt time.Time `gorm:"column:updated_at" json:"updated_at"`

	ServiceRequest *ServiceRequest `gorm:"foreignKey:ServiceRequestID;references:ID" json:"-"`
}

func (Payment) TableName() string { return "payments" }

// Evidence replica la tabla `evidences`.
const (
	EvidenceBefore = "before"
	EvidenceAfter  = "after"
)

type Evidence struct {
	ID               int64   `gorm:"primaryKey" json:"id"`
	ServiceRequestID int64   `gorm:"column:service_request_id" json:"service_request_id"`
	Type             string  `gorm:"column:type" json:"type"`
	FilePath         string  `gorm:"column:file_path" json:"file_path"`
	Notes            *string `gorm:"column:notes" json:"notes"`

	CreatedAt time.Time `gorm:"column:created_at" json:"created_at"`
	UpdatedAt time.Time `gorm:"column:updated_at" json:"updated_at"`

	ServiceRequest *ServiceRequest `gorm:"foreignKey:ServiceRequestID;references:ID" json:"-"`
}

func (Evidence) TableName() string { return "evidences" }
