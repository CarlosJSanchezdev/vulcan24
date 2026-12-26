package dto

// ---------- F6: cuenta, contactos de emergencia y Moto SOS ----------

// UpdateProfileRequest — PUT /api/auth/me. Todos los campos son opcionales: los
// ausentes no se modifican. El correo no se edita aquí (es el identificador de
// sesión); la contraseña exige `current_password`.
type UpdateProfileRequest struct {
	Name             *string `json:"name"`
	Phone            *string `json:"phone"`
	Password         *string `json:"password"`
	CurrentPassword  *string `json:"current_password"`
	PrimaryVehicleID *int64  `json:"primary_vehicle_id"`
}

// EmergencyContactRequest — POST/PUT /api/emergency-contacts.
type EmergencyContactRequest struct {
	Name         string  `json:"name"`
	Phone        string  `json:"phone"`
	Relationship *string `json:"relationship"`
}

// EmergencyContactOut — JSON de un contacto de emergencia.
type EmergencyContactOut struct {
	ID           int64   `json:"id"`
	Name         string  `json:"name"`
	Phone        string  `json:"phone"`
	Relationship *string `json:"relationship"`
	CreatedAt    string  `json:"created_at"`
}

// SOSCreateRequest — POST /api/sos. La latitud/longitud son obligatorias
// (alerta GPS); el vehículo y el mensaje son opcionales.
type SOSCreateRequest struct {
	Latitude  *float64 `json:"latitude"`
	Longitude *float64 `json:"longitude"`
	VehicleID *int64   `json:"vehicle_id"`
	Message   *string  `json:"message"`
}

// SOSAlertOut — JSON de una alerta Moto SOS.
type SOSAlertOut struct {
	ID         int64   `json:"id"`
	VehicleID  *int64  `json:"vehicle_id"`
	Latitude   float64 `json:"latitude"`
	Longitude  float64 `json:"longitude"`
	Message    *string `json:"message"`
	Status     string  `json:"status"`
	CreatedAt  string  `json:"created_at"`
	ResolvedAt *string `json:"resolved_at"`
}
