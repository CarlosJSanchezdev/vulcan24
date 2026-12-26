package httpx

import (
	"encoding/json"
	"fmt"
	"net/http"
	"sort"
)

// Envelope helpers con paridad a las respuestas JSON de Laravel:
//   - {"message": "..."}                    (admin/roles, Laravel `response()->json(['message' => ...])`)
//   - {"error": "..."}                      (controllers API actuales)
//   - {"errors": {...}}                     (validación Laravel 422)
//   - {"message": ..., "request": {...}}    (service requests)

func JSON(w http.ResponseWriter, status int, v any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(v)
}

func Error(w http.ResponseWriter, status int, msg string) {
	JSON(w, status, map[string]string{"error": msg})
}

func NotFound(w http.ResponseWriter, msg string) {
	JSON(w, http.StatusNotFound, map[string]string{"message": msg})
}

// ModelNotFound — paridad exacta del mensaje de route-model-binding de Laravel:
// "No query results for model [App\Models\ServiceRequest] 999".
func ModelNotFound(w http.ResponseWriter, model string, id any) {
	NotFound(w, fmt.Sprintf("No query results for model [App\\Models\\%s] %v", model, id))
}

func Message(w http.ResponseWriter, status int, msg string) {
	JSON(w, status, map[string]string{"message": msg})
}

func Unauthenticated(w http.ResponseWriter) {
	// Paridad: Laravel `{"message": "Unauthenticated."}` 401
	JSON(w, http.StatusUnauthorized, map[string]string{"message": "Unauthenticated."})
}

// ValidationErrorsOnly replica `Validator::make(...)->fails()` de Laravel, que
// responde solo {"errors": {...}} sin `message` (auth: register/login/forgot).
func ValidationErrorsOnly(w http.ResponseWriter, errs map[string][]string) {
	JSON(w, http.StatusUnprocessableEntity, map[string]any{"errors": errs})
}

func ValidationErrors(w http.ResponseWriter, errs map[string][]string) {
	// Paridad Laravel: {"message": "<primer error>", "errors": {...}}.
	// Si hay más de uno, el mensaje agrega "(and N more errors)". El mapa no
	// conserva orden, así que el "primero" se elige por campo alfabético
	// (determinista); el cliente usa `errors`, no `message`.
	body := map[string]any{"errors": errs}
	if msg := firstValidationMessage(errs); msg != "" {
		body["message"] = msg
	}
	JSON(w, http.StatusUnprocessableEntity, body)
}

func firstValidationMessage(errs map[string][]string) string {
	fields := make([]string, 0, len(errs))
	total := 0
	for f, msgs := range errs {
		fields = append(fields, f)
		total += len(msgs)
	}
	if len(fields) == 0 {
		return ""
	}
	sort.Strings(fields)
	msgs := errs[fields[0]]
	if len(msgs) == 0 {
		return ""
	}
	msg := msgs[0]
	switch extra := total - 1; {
	case extra == 1:
		msg += " (and 1 more error)"
	case extra > 1:
		msg += fmt.Sprintf(" (and %d more errors)", extra)
	}
	return msg
}

// SingleError valida y construye el mapa de un único campo con error,
// estilo {"field": ["msg"]}.
func SingleError(field, msg string) map[string][]string {
	return map[string][]string{field: {msg}}
}
