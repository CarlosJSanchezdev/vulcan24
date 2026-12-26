package handlers

import (
	"errors"
	"io"
	"net/http"

	"gorm.io/gorm"

	"github.com/roadassist/backend/internal/dto"
	"github.com/roadassist/backend/internal/httpx"
	"github.com/roadassist/backend/internal/middleware"
	"github.com/roadassist/backend/internal/models"
	"github.com/roadassist/backend/internal/services"
)

// PaymentHandler — paridad de PaymentController (store/show/callback).
type PaymentHandler struct {
	db    *gorm.DB
	wompi *services.WompiService
}

func NewPaymentHandler(db *gorm.DB, wompi *services.WompiService) *PaymentHandler {
	return &PaymentHandler{db: db, wompi: wompi}
}

// storeRequest — StorePaymentRequest. payment_gateway validado pero
// funcionalmente ignorado (paridad documentada del código Laravel).
type paymentStoreRequest struct {
	ServiceRequestID *int64  `json:"service_request_id"`
	Method           *string `json:"method"`
	PaymentGateway   *string `json:"payment_gateway"`
}

var paymentMethods = map[string]bool{
	models.MethodPSE: true, models.MethodDebitCard: true, models.MethodCreditCard: true,
	models.MethodNequi: true, models.MethodDaviplata: true, models.MethodCash: true,
}

func (h *PaymentHandler) Store(w http.ResponseWriter, r *http.Request) {
	u := middleware.UserFromCtx(r)
	if u == nil {
		httpx.Unauthenticated(w)
		return
	}

	var in paymentStoreRequest
	if err := decodeJSON(r, &in); err != nil {
		httpx.Error(w, http.StatusUnprocessableEntity, "Datos inválidos")
		return
	}

	errs := map[string][]string{}
	if in.ServiceRequestID == nil {
		errs["service_request_id"] = []string{"El campo service request id es obligatorio."}
	} else {
		// Rule::exists(...)->where('user_id', remitente) — paridad
		var cnt int64
		h.db.WithContext(r.Context()).Model(&models.ServiceRequest{}).
			Where("id = ? AND user_id = ?", *in.ServiceRequestID, u.ID).Count(&cnt)
		if cnt == 0 {
			errs["service_request_id"] = []string{"El service request id seleccionado no es válido."}
		}
	}
	if in.Method == nil || !paymentMethods[*in.Method] {
		errs["method"] = []string{"El método de pago seleccionado no es válido."}
	}
	if in.PaymentGateway != nil && *in.PaymentGateway != "" &&
		*in.PaymentGateway != "wompi" && *in.PaymentGateway != "mercadopago" {
		errs["payment_gateway"] = []string{"El gateway debe ser wompi o mercadopago."}
	}
	if len(errs) > 0 {
		httpx.ValidationErrors(w, errs)
		return
	}

	// ServiceRequest::with('user')->findOrFail
	var sr models.ServiceRequest
	if err := h.db.WithContext(r.Context()).
		Preload("User").Preload("Payment").Preload("Service").
		First(&sr, *in.ServiceRequestID).Error; err != nil {
		if errors.Is(err, gorm.ErrRecordNotFound) {
			httpx.ModelNotFound(w, "ServiceRequest", *in.ServiceRequestID)
			return
		}
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}

	// 403 inalcanzable por la validación de ownership, replicado igual.
	if sr.UserID != u.ID {
		httpx.Error(w, http.StatusForbidden, "Unauthorized")
		return
	}
	if sr.Payment != nil && sr.Payment.ID != 0 {
		httpx.Error(w, http.StatusUnprocessableEntity, "Payment already exists")
		return
	}
	if sr.Status != models.StatusFinished {
		httpx.Error(w, http.StatusUnprocessableEntity,
			"Service must be completed before payment")
		return
	}

	// WompiService::createPayment — total_price ?? service.base_price
	amount := 0.0
	if sr.TotalPrice != nil {
		amount = *sr.TotalPrice
	} else if sr.Service != nil {
		amount = sr.Service.BasePrice
	}

	// montar el model SerRequest para el payload de Wompi
	wsr := sr
	wsr.TotalPrice = sr.TotalPrice
	outcome, err := h.wompi.CreatePayment(&wsr, *in.Method)
	if err != nil {
		var pe services.PaymentError
		if errors.As(err, &pe) {
			httpx.Error(w, http.StatusUnprocessableEntity, pe.Msg)
			return
		}
		httpx.Error(w, http.StatusUnprocessableEntity, "Payment creation failed")
		return
	}
	_ = amount

	payment := models.Payment{
		ServiceRequestID: sr.ID,
		Method:           *in.Method,
		Amount:           amount,
		Status:           models.PaymentPending,
		TransactionID:    strPtr(outcome.Reference),
		PaymentGateway:   "wompi",
		PaymentLink:      strPtr(outcome.PaymentLink),
	}
	if err := h.db.WithContext(r.Context()).Create(&payment).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}

	httpx.JSON(w, http.StatusCreated, map[string]any{
		"message":      "Payment initiated successfully",
		"payment":      dto.PaymentResource(&payment),
		"payment_link": outcome.PaymentLink,
	})
}

func (h *PaymentHandler) Show(w http.ResponseWriter, r *http.Request) {
	u := middleware.UserFromCtx(r)
	if u == nil {
		httpx.Unauthenticated(w)
		return
	}

	id, ok := requireID(w, r, "Payment")
	if !ok {
		return
	}
	var p models.Payment
	if err := h.db.WithContext(r.Context()).First(&p, id).Error; err != nil {
		if errors.Is(err, gorm.ErrRecordNotFound) {
			httpx.ModelNotFound(w, "Payment", id)
			return
		}
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}

	// $payment->serviceRequest->user_id (lazy) vs dueño / admin
	var ownerID int64
	if err := h.db.WithContext(r.Context()).Model(&models.ServiceRequest{}).
		Where("id = ?", p.ServiceRequestID).
		Select("user_id").Scan(&ownerID).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}
	if ownerID != u.ID && u.Role != models.RoleAdmin {
		httpx.Error(w, http.StatusForbidden, "Unauthorized")
		return
	}

	httpx.JSON(w, http.StatusOK, dto.PaymentResource(&p))
}

// Callback — webhook público de Wompi (paridad routes/api.php sin middleware).
//
// Valida la firma SHA256 del evento (`signature.checksum` o cabecera
// `X-Event-Checksum`) antes de tocar el pago. Sin firma válida → 401. Falla
// cerrado si `WOMPI_EVENTS_SECRET` no está configurado.
func (h *PaymentHandler) Callback(w http.ResponseWriter, r *http.Request) {
	raw, err := io.ReadAll(http.MaxBytesReader(w, r.Body, 1<<20))
	if err != nil {
		httpx.Error(w, http.StatusBadRequest, "Cuerpo inválido")
		return
	}

	transactionID, status, err := h.wompi.ValidateEvent(raw, r.Header.Get("X-Event-Checksum"))
	if err != nil {
		httpx.Error(w, http.StatusUnauthorized, "Firma del evento inválida")
		return
	}

	var p models.Payment
	if err := h.db.WithContext(r.Context()).
		Where("transaction_id = ?", transactionID).
		First(&p).Error; err != nil {
		if errors.Is(err, gorm.ErrRecordNotFound) {
			httpx.Error(w, http.StatusNotFound, "Payment not found")
			return
		}
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}

	if err := h.db.WithContext(r.Context()).Model(&p).
		Update("status", matchStatus(status)).Error; err != nil {
		httpx.Error(w, http.StatusInternalServerError, "Error interno")
		return
	}

	httpx.Message(w, http.StatusOK, "Payment status updated")
}

// matchStatus — paridad del match() de Laravel con default 'pending'.
// Estados de transacción de Wompi: APPROVED, DECLINED, VOIDED, ERROR.
func matchStatus(raw string) string {
	switch raw {
	case "APPROVED":
		return models.PaymentCompleted
	case "REJECTED", "FAILED", "DECLINED", "VOIDED", "ERROR":
		return models.PaymentFailed
	case "REFUNDED":
		return models.PaymentRefunded
	default:
		return models.PaymentPending
	}
}

func strPtr(s string) *string { return &s }
