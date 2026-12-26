package services

import (
	"bytes"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"math"
	"math/rand"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/roadassist/backend/internal/models"
)

// WompiService — paridad de App\Services\WompiService.
// ErrPayment se mapea a 422 {'error': <msg>} en el controller (mismo shape
// que Laravel cuando wompiResult['success'] es false).
type WompiService struct {
	PublicKey    string
	PrivateKey   string
	EventsSecret string
	Currency     string
	Sandbox      bool
	HTTP         *http.Client
	AppURL       string
}

// PaymentError — error visible del gateway (422 en el controller).
type PaymentError struct{ Msg string }

func (e PaymentError) Error() string { return e.Msg }

func NewWompiService(publicKey, privateKey, eventsSecret, currency, appURL string, sandbox bool) *WompiService {
	if currency == "" {
		currency = "COP"
	}
	return &WompiService{
		PublicKey:    publicKey,
		PrivateKey:   privateKey,
		EventsSecret: eventsSecret,
		Currency:     currency,
		AppURL:       appURL,
		Sandbox:      sandbox,
		HTTP:         &http.Client{Timeout: 10 * time.Second},
	}
}

// WompiEvent — cuerpo del webhook de eventos de Wompi.
type WompiEvent struct {
	Event     string          `json:"event"`
	Data      json.RawMessage `json:"data"`
	Signature struct {
		Checksum   string   `json:"checksum"`
		Properties []string `json:"properties"`
	} `json:"signature"`
	Timestamp int64  `json:"timestamp"`
	SentAt    string `json:"sent_at"`
}

// ValidateEvent comprueba la autenticidad de un webhook de Wompi y devuelve
// (transaction_id, status) del evento.
//
// checksum = SHA256( concat(valores de signature.properties en orden) + timestamp + events_secret )
// El checksum llega en `signature.checksum` o en la cabecera `X-Event-Checksum`.
// Ver https://docs.wompi.co/en/docs/colombia/eventos/
//
// Falla cerrado: si no hay `WOMPI_EVENTS_SECRET` configurado, rechaza el evento.
func (s *WompiService) ValidateEvent(raw []byte, headerChecksum string) (transactionID, status string, err error) {
	if s.EventsSecret == "" {
		return "", "", errors.New("WOMPI_EVENTS_SECRET no configurado")
	}

	var ev WompiEvent
	if err := json.Unmarshal(raw, &ev); err != nil {
		return "", "", fmt.Errorf("payload inválido: %w", err)
	}

	checksum := headerChecksum
	if checksum == "" {
		checksum = ev.Signature.Checksum
	}
	if checksum == "" {
		return "", "", errors.New("falta el checksum del evento")
	}
	if len(ev.Signature.Properties) == 0 {
		return "", "", errors.New("faltan las propiedades firmadas")
	}

	var data map[string]any
	if err := json.Unmarshal(ev.Data, &data); err != nil {
		return "", "", fmt.Errorf("data inválido: %w", err)
	}

	var b strings.Builder
	for _, prop := range ev.Signature.Properties {
		value, ok := lookupEventPath(data, prop)
		if !ok {
			return "", "", fmt.Errorf("propiedad firmada no encontrada: %s", prop)
		}
		b.WriteString(formatEventValue(value))
	}
	b.WriteString(strconv.FormatInt(ev.Timestamp, 10))
	b.WriteString(s.EventsSecret)

	sum := sha256.Sum256([]byte(b.String()))
	if !strings.EqualFold(hex.EncodeToString(sum[:]), checksum) {
		return "", "", errors.New("checksum inválido")
	}

	id, _ := lookupEventPath(data, "transaction.id")
	st, _ := lookupEventPath(data, "transaction.status")
	return formatEventValue(id), formatEventValue(st), nil
}

// lookupEventPath resuelve rutas con puntos ("transaction.id") sobre el data del evento.
func lookupEventPath(data map[string]any, path string) (any, bool) {
	var current any = data
	for _, part := range strings.Split(path, ".") {
		m, ok := current.(map[string]any)
		if !ok {
			return nil, false
		}
		current, ok = m[part]
		if !ok {
			return nil, false
		}
	}
	return current, true
}

// formatEventValue reproduce la representación que Wompi usa al concatenar:
// enteros sin decimal, textos tal cual.
func formatEventValue(value any) string {
	switch v := value.(type) {
	case string:
		return v
	case float64:
		if v == math.Trunc(v) {
			return strconv.FormatInt(int64(v), 10)
		}
		return strconv.FormatFloat(v, 'f', -1, 64)
	case bool:
		return strconv.FormatBool(v)
	case nil:
		return ""
	default:
		return fmt.Sprintf("%v", v)
	}
}

// HasKeys indica si hay credenciales configuradas (dev-lab sin red).
func (s *WompiService) HasKeys() bool { return s.PublicKey != "" && s.PrivateKey != "" }

func (s *WompiService) baseURL() string {
	if s.Sandbox {
		return "https://sandbox.wompi.co/v1"
	}
	return "https://production.wompi.co/v1"
}

// WompiMapPaymentMethod — paridad del match() de Laravel.
func WompiMapPaymentMethod(method string) string {
	switch method {
	case "pse":
		return "PSE"
	case "credit_card", "debit_card", "cash":
		return "CARD"
	case "nequi":
		return "Nequi"
	case "daviplata":
		return "Daviplata"
	default:
		return "CARD"
	}
}

// PaymentOutcome — paridad del arreglo {payment_link, reference} con success=true.
type PaymentOutcome struct {
	PaymentLink string
	Reference   string
}

// CreatePayment — POST /payment_links en Wompi. Devuelve ErrPayment al fallo.
// Con `HasKeys()==false` NO se hace HTTP (dev local): mismo shape de error
// que el fallback PHP ('Payment creation failed') → 422 en el controller.
func (s *WompiService) CreatePayment(sr *models.ServiceRequest, method string) (PaymentOutcome, error) {
	acceptance, err := s.getAcceptanceToken()
	if err != nil {
		return PaymentOutcome{}, err
	}
	reference := "REQ-" + itoa64(sr.ID) + "-" + randomStr8()

	// (int)($request->total_price * 100) — null*100 → 0 (misma aritmética PHP)
	amount := 0
	if sr.TotalPrice != nil {
		amount = int(*sr.TotalPrice * 100)
	}

	payload := map[string]any{
		"amount":           amount,
		"currency":         s.Currency,
		"reference":        reference,
		"customer_email":   sr.User.Email,
		"payment_method":   map[string]any{"type": WompiMapPaymentMethod(method)},
		"acceptance_token": acceptance,
		"redirect_url":     s.AppURL + "/payments/callback",
	}
	body, _ := json.Marshal(payload)

	req, err := http.NewRequest(http.MethodPost, s.baseURL()+"/payment_links", bytes.NewReader(body))
	if err != nil {
		return PaymentOutcome{}, PaymentError{Msg: "Payment creation failed"}
	}
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("Authorization", "Bearer "+s.PrivateKey)

	out := struct {
		Data struct {
			RedirectURL string `json:"redirect_url"`
		} `json:"data"`
		Error *struct {
			Message string `json:"message"`
		} `json:"error"`
	}{}
	resp, err := s.HTTP.Do(req)
	if err != nil {
		// $e->getMessage() — el texto varía; el cliente solo le importa 422
		return PaymentOutcome{}, PaymentError{Msg: "Payment creation failed"}
	}
	defer resp.Body.Close()
	if err := json.NewDecoder(resp.Body).Decode(&out); err != nil {
		return PaymentOutcome{}, PaymentError{Msg: "Payment creation failed"}
	}
	if resp.StatusCode >= 400 || out.Error != nil {
		if out.Error != nil && out.Error.Message != "" {
			return PaymentOutcome{}, PaymentError{Msg: out.Error.Message}
		}
		return PaymentOutcome{}, PaymentError{Msg: "Payment creation failed"}
	}
	return PaymentOutcome{PaymentLink: out.Data.RedirectURL, Reference: reference}, nil
}

// getAcceptanceToken — GET /merchants/{publicKey}.
func (s *WompiService) getAcceptanceToken() (string, error) {
	if !s.HasKeys() {
		// Paridad dev: PHP con llaves vacías recibiría 401/'error' del sandbox
		// → mismo resultado terminal: Payment creation failed.
		return "", PaymentError{Msg: "Payment creation failed"}
	}
	req, err := http.NewRequest(http.MethodGet, s.baseURL()+"/merchants/"+s.PublicKey, nil)
	if err != nil {
		return "", PaymentError{Msg: "Payment creation failed"}
	}
	resp, err := s.HTTP.Do(req)
	if err != nil {
		return "", PaymentError{Msg: "Payment creation failed"}
	}
	defer resp.Body.Close()
	out := struct {
		Data struct {
			PresignedAcceptance struct {
				AcceptanceToken string `json:"acceptance_token"`
			} `json:"presigned_acceptance"`
		} `json:"data"`
	}{}
	if err := json.NewDecoder(resp.Body).Decode(&out); err != nil {
		return "", PaymentError{Msg: "Payment creation failed"}
	}
	if resp.StatusCode >= 400 {
		return "", PaymentError{Msg: "Payment creation failed"}
	}
	return out.Data.PresignedAcceptance.AcceptanceToken, nil
}

// Status — paridad getStatus(): estado de una transacción ("APPROVED", etc).
func (s *WompiService) Status(transactionID string) (string, error) {
	if !s.HasKeys() {
		return "", PaymentError{Msg: "Payment status unavailable"}
	}
	req, err := http.NewRequest(http.MethodGet, s.baseURL()+"/transactions/"+transactionID, nil)
	if err != nil {
		return "", PaymentError{Msg: "Payment status unavailable"}
	}
	req.Header.Set("Authorization", "Bearer "+s.PrivateKey)
	resp, err := s.HTTP.Do(req)
	if err != nil {
		return "", PaymentError{Msg: "Payment status unavailable"}
	}
	defer resp.Body.Close()
	out := struct {
		Data struct {
			Status string `json:"status"`
		} `json:"data"`
	}{}
	if err := json.NewDecoder(resp.Body).Decode(&out); err != nil {
		return "", PaymentError{Msg: "Payment status unavailable"}
	}
	if resp.StatusCode >= 400 {
		return "", PaymentError{Msg: "Payment status unavailable"}
	}
	return out.Data.Status, nil
}

// helpers

func itoa64(v int64) string {
	return fmtInt(v)
}

func fmtInt(v int64) string {
	if v == 0 {
		return "0"
	}
	neg := v < 0
	if neg {
		v = -v
	}
	var d [20]byte
	i := len(d)
	for v > 0 {
		i--
		d[i] = byte('0' + v%10)
		v /= 10
	}
	if neg {
		i--
		d[i] = '-'
	}
	return string(d[i:])
}

const alphanum = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"

// randomStr8 — paridad Str::random(8).
func randomStr8() string {
	r := rand.New(rand.NewSource(time.Now().UnixNano()))
	b := make([]byte, 8)
	for i := range b {
		b[i] = alphanum[r.Intn(len(alphanum))]
	}
	return string(b)
}
