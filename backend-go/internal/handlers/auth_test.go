package handlers_test

import (
	"bytes"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"sort"
	"strings"
	"testing"
	"time"

	"gorm.io/driver/postgres"
	"gorm.io/gorm"

	"github.com/roadassist/backend/internal/auth"
	"github.com/roadassist/backend/internal/config"
	"github.com/roadassist/backend/internal/server"
	"github.com/roadassist/backend/internal/services"
)

// ---------- Fixtures ----------

// testDB abre la BD de pruebas. Fallback default: roadassist_go_test en el
// postgres de docker-compose (igual que CI usa roadassist_go_test).
func testDB(t *testing.T) *gorm.DB {
	t.Helper()

	dsn := os.Getenv("TEST_DATABASE_URL")
	if dsn == "" {
		dsn = os.Getenv("DATABASE_URL")
	}
	explicit := dsn != ""
	if dsn == "" {
		dsn = "host=127.0.0.1 user=postgres password=postgres dbname=roadassist_go_test port=5432 sslmode=disable"
	}

	db, err := gorm.Open(postgres.Open(dsn), &gorm.Config{})
	if err != nil {
		if explicit {
			// En CI la BD es obligatoria: un skip silencioso haría pasar el job
			// sin ejecutar ningún test.
			t.Fatalf("no se pudo conectar a TEST_DATABASE_URL: %v", err)
		}
		t.Skip("sin base de datos de pruebas disponible: " + err.Error())
	}
	migrateUp(t, db)
	t.Cleanup(func() {
		// Aislamiento total entre tests: users/services arrastran (CASCADE)
		// technicians, vehicles, requests, payments, evidences, ratings, rates.
		db.Exec("TRUNCATE users, services RESTART IDENTITY CASCADE")
	})
	return db
}

// migrateUp aplica las migraciones SQL *.up.sql en orden alfabético.
func migrateUp(t *testing.T, db *gorm.DB) {
	t.Helper()

	dir := filepath.Join("..", "..", "migrations")
	entries, err := os.ReadDir(dir)
	if err != nil {
		t.Fatalf("leyendo migraciones: %v", err)
	}
	var ups []string
	for _, e := range entries {
		name := e.Name()
		if strings.HasSuffix(name, ".up.sql") {
			ups = append(ups, name)
		}
	}
	sort.Strings(ups)
	for _, name := range ups {
		sqlf, rerr := os.ReadFile(filepath.Join(dir, name))
		if rerr != nil {
			t.Fatalf("leyendo %s: %v", name, rerr)
		}
		if err := db.Exec(string(sqlf)).Error; err != nil {
			t.Fatalf("migración %s falló: %v", name, err)
		}
	}
}

func testJwtManager() *auth.Manager {
	return auth.NewManager("test-secret", time.Hour, nil)
}

func testConfig() *config.Config {
	return &config.Config{
		AppEnv:                 "test",
		RateLimitPerMinute:     1000,
		AuthRateLimitPerMinute: 1000,
		JWTSecret:              "test-secret",
		JWTTTLMinutes:          time.Hour,
		BcryptRounds:           4, // velocidad de test; producción usa 12
		WompiEventsSecret:      "test_events_secret",
	}
}

func newRouter(t *testing.T) (*gorm.DB, http.Handler) {
	t.Helper()
	db := testDB(t)
	cfg := testConfig()
	jm := auth.NewManager(cfg.JWTSecret, cfg.JWTTTLMinutes, nil)
	return db, server.New(cfg, db, jm, services.NewRateCalculator())
}

func doJSON(t *testing.T, h http.Handler, method, path string, body any, token string) *httptest.ResponseRecorder {
	t.Helper()
	var buf bytes.Buffer
	if body != nil {
		if err := json.NewEncoder(&buf).Encode(body); err != nil {
			t.Fatalf("codificando body: %v", err)
		}
	}
	req := httptest.NewRequest(method, path, &buf)
	req.Header.Set("Content-Type", "application/json")
	if token != "" {
		req.Header.Set("Authorization", "Bearer "+token)
	}
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)
	return rec
}

type loginResponse struct {
	Token     string `json:"token"`
	TokenType string `json:"token_type"`
	ExpiresIn int64  `json:"expires_in"`
}

func (l loginResponse) ToAny() any { return l }

// ---------- Tests ----------

func TestRegisterCreatesTechnicianProfile(t *testing.T) {
	_, h := newRouter(t)

	rec := doJSON(t, h, http.MethodPost, "/api/auth/register", map[string]any{
		"name":                  "Juan Técnico",
		"email":                 "juan.tecnico@example.com",
		"password":              "password",
		"password_confirmation": "password",
		"role":                  "technician",
	}, "")

	if rec.Code != http.StatusCreated {
		t.Fatalf("esperaba 201, got %d: %s", rec.Code, rec.Body.String())
	}
	var out struct {
		Message string `json:"message"`
		User    struct {
			Email string `json:"email"`
			Role  string `json:"role"`
			Tech  *struct {
				ID           int64  `json:"id"`
				Specialty    string `json:"specialty"`
				Availability bool   `json:"availability"`
			} `json:"technician"`
		} `json:"user"`
		Token     string `json:"token"`
		TokenType string `json:"token_type"`
		ExpiresIn int64  `json:"expires_in"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &out); err != nil {
		t.Fatalf("cuerpo no es JSON válido: %v", err)
	}
	if out.User.Email != "juan.tecnico@example.com" {
		t.Fatalf("email != esperado: %q", out.User.Email)
	}
	if out.User.Role != "technician" {
		t.Fatalf("role != technician: %q", out.User.Role)
	}
	if out.User.Tech == nil {
		t.Fatalf("technician perfil no creado")
	}
	if out.User.Tech.Specialty != "Mecánica general" {
		t.Fatalf("specialty != 'Mecánica general': %q", out.User.Tech.Specialty)
	}
	if out.User.Tech.Availability {
		t.Fatalf("technician debería nacer no disponible (availability=false)")
	}
	if out.Token == "" || out.TokenType != "bearer" || out.ExpiresIn != 3600 {
		t.Fatalf("payload de token inválido: %+v", out)
	}
}

func TestRegisterClientDefaultsToClient(t *testing.T) {
	_, h := newRouter(t)
	rec := doJSON(t, h, http.MethodPost, "/api/auth/register", map[string]any{
		"name":                  "Carlos Cliente",
		"email":                 "carlos.cliente@example.com",
		"password":              "password",
		"password_confirmation": "password",
	}, "")
	if rec.Code != http.StatusCreated {
		t.Fatalf("esperaba 201, got %d: %s", rec.Code, rec.Body.String())
	}
	var out map[string]any
	if err := json.Unmarshal(rec.Body.Bytes(), &out); err != nil {
		t.Fatalf("cuerpo inválido: %v", err)
	}
	user := out["user"].(map[string]any)
	if user["role"] != "client" {
		t.Fatalf("role != client: %v", user["role"])
	}
	if user["technician"] != nil {
		t.Fatalf("cliente no debería tener technician: %v", user["technician"])
	}
}

func TestRegisterDuplicateEmail422(t *testing.T) {
	_, h := newRouter(t)
	body := map[string]any{
		"name":                  "Dup",
		"email":                 "dup@example.com",
		"password":              "password",
		"password_confirmation": "password",
	}
	first := doJSON(t, h, http.MethodPost, "/api/auth/register", body, "")
	if first.Code != http.StatusCreated {
		t.Fatalf("primer registro esperaba 201, got %d", first.Code)
	}
	second := doJSON(t, h, http.MethodPost, "/api/auth/register", body, "")
	if second.Code != http.StatusUnprocessableEntity {
		t.Fatalf("duplicado esperaba 422, got %d", second.Code)
	}
	if !strings.Contains(second.Body.String(), "email") {
		t.Fatalf("422 sin errores de email: %s", second.Body.String())
	}
}

func TestRegisterValidation(t *testing.T) {
	_, h := newRouter(t)

	cases := []struct {
		name  string
		body  map[string]any
		field string
	}{
		{"nombre corto", map[string]any{"name": "", "email": "abc@example.com", "password": "password"}, "name"},
		{"email invalido", map[string]any{"name": "X", "email": "no-email", "password": "password"}, "email"},
		{"password corto", map[string]any{"name": "X", "email": "abc2@example.com", "password": "123"}, "password"},
		{"role invalido", map[string]any{"name": "X", "email": "abc3@example.com", "password": "password", "role": "hacker"}, "role"},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			rec := doJSON(t, h, http.MethodPost, "/api/auth/register", tc.body, "")
			if rec.Code != http.StatusUnprocessableEntity {
				t.Fatalf("esperaba 422, got %d: %s", rec.Code, rec.Body.String())
			}
			if !strings.Contains(rec.Body.String(), tc.field) {
				t.Fatalf("respuesta sin campo %s: %s", tc.field, rec.Body.String())
			}
		})
	}
}

func TestLoginOkAndPayload(t *testing.T) {
	_, h := newRouter(t)
	regs := doJSON(t, h, http.MethodPost, "/api/auth/register", map[string]any{
		"name":                  "Login Man",
		"email":                 "loginman@example.com",
		"password":              "password",
		"password_confirmation": "password",
	}, "")
	if regs.Code != http.StatusCreated {
		t.Fatalf("registro esperaba 201, got %d", regs.Code)
	}

	rec := doJSON(t, h, http.MethodPost, "/api/auth/login", map[string]any{
		"email":    "loginman@example.com",
		"password": "password",
	}, "")
	if rec.Code != http.StatusOK {
		t.Fatalf("login esperaba 200, got %d: %s", rec.Code, rec.Body.String())
	}
	var lr loginResponse
	if err := json.Unmarshal(rec.Body.Bytes(), &lr); err != nil {
		t.Fatalf("cuerpo inválido: %v", err)
	}
	if lr.Token == "" || lr.TokenType != "bearer" || lr.ExpiresIn != 3600 {
		t.Fatalf("payload token inválido: %+v", lr)
	}
}

func TestLoginWrongPassword401(t *testing.T) {
	_, h := newRouter(t)
	doJSON(t, h, http.MethodPost, "/api/auth/register", map[string]any{
		"name": "Wrong Pass", "email": "wrongpass@example.com", "password": "password", "password_confirmation": "password",
	}, "")
	rec := doJSON(t, h, http.MethodPost, "/api/auth/login", map[string]any{
		"email": "wrongpass@example.com", "password": "wrong-password",
	}, "")
	if rec.Code != http.StatusUnauthorized {
		t.Fatalf("esperaba 401, got %d", rec.Code)
	}
	if !strings.Contains(rec.Body.String(), "Invalid credentials") {
		t.Fatalf("mensaje esperado: %s", rec.Body.String())
	}
}

func TestLoginNormalizesEmailCase(t *testing.T) {
	// Bug histórico documentado: teclados capitalizan y la DB case-sensitive
	// no encontraba el usuario. Registro guarda minúscula; login con MAYÚSCULAS
	// debe resolver el mismo usuario.
	_, h := newRouter(t)
	doJSON(t, h, http.MethodPost, "/api/auth/register", map[string]any{
		"name": "Sensible", "email": "Cjsatlas@example.com", "password": "password", "password_confirmation": "password",
	}, "")

	// Verificar que se almacenó en minúscula (paridad del registro PHP).
	rec := doJSON(t, h, http.MethodPost, "/api/auth/login", map[string]any{
		"email": "CJSATLAS@EXAMPLE.COM", "password": "password",
	}, "")
	if rec.Code != http.StatusOK {
		t.Fatalf("login con mayúsculas esperaba 200, got %d: %s", rec.Code, rec.Body.String())
	}
}

func TestMeWithToken(t *testing.T) {
	_, h := newRouter(t)
	reg := doJSON(t, h, http.MethodPost, "/api/auth/register", map[string]any{
		"name": "Me Man", "email": "me.man@example.com", "password": "password", "password_confirmation": "password", "role": "technician",
	}, "")
	var regOut struct {
		User struct {
			ID   int64 `json:"id"`
			Tech *struct {
				ID int64 `json:"id"`
			} `json:"technician"`
		} `json:"user"`
		Token string `json:"token"`
	}
	if err := json.Unmarshal(reg.Body.Bytes(), &regOut); err != nil {
		t.Fatalf("cuerpo inválido: %v", err)
	}

	rec := doJSON(t, h, http.MethodGet, "/api/auth/me", nil, regOut.Token)
	if rec.Code != http.StatusOK {
		t.Fatalf("/me esperaba 200, got %d: %s", rec.Code, rec.Body.String())
	}
	var me map[string]any
	if err := json.Unmarshal(rec.Body.Bytes(), &me); err != nil {
		t.Fatalf("/me cuerpo inválido: %v", err)
	}
	if me["email"] != "me.man@example.com" {
		t.Fatalf("email != esperado: %v", me["email"])
	}
	tech, ok := me["technician"].(map[string]any)
	if !ok {
		t.Fatalf("/me sin technician: %v", me["technician"])
	}
	techID, _ := tech["id"].(float64)
	if int64(techID) != regOut.User.Tech.ID {
		t.Fatalf("technician.id != esperado: %v vs %v", techID, regOut.User.Tech.ID)
	}
	// Nunca debe salir el password por JSON:
	if _, has := me["password"]; has {
		t.Fatalf("/me filtra password")
	}
	if _, has := me["remember_token"]; has {
		t.Fatalf("/me filtra remember_token")
	}
}

func TestMeWithoutToken401(t *testing.T) {
	_, h := newRouter(t)
	rec := doJSON(t, h, http.MethodGet, "/api/auth/me", nil, "")
	if rec.Code != http.StatusUnauthorized {
		t.Fatalf("esperaba 401, got %d", rec.Code)
	}
	if !strings.Contains(rec.Body.String(), "Unauthenticated") {
		t.Fatalf("cuerpo de 401 inesperado: %s", rec.Body.String())
	}
}

func TestRefreshIssuesNewToken(t *testing.T) {
	_, h := newRouter(t)
	reg := doJSON(t, h, http.MethodPost, "/api/auth/register", map[string]any{
		"name": "Ref Man", "email": "ref.man@example.com", "password": "password", "password_confirmation": "password",
	}, "")
	var regOut loginResponse
	if err := json.Unmarshal(reg.Body.Bytes(), &regOut); err != nil {
		t.Fatalf("registro inválido: %v", err)
	}

	rec := doJSON(t, h, http.MethodPost, "/api/auth/refresh", nil, regOut.Token)
	if rec.Code != http.StatusOK {
		t.Fatalf("refresh esperaba 200, got %d: %s", rec.Code, rec.Body.String())
	}
	var lr loginResponse
	if err := json.Unmarshal(rec.Body.Bytes(), &lr); err != nil {
		t.Fatalf("refresh inválido: %v", err)
	}
	if lr.Token == "" {
		t.Fatalf("token vacío tras refresh")
	}
	if lr.Token == regOut.Token {
		t.Fatalf("refresh devolvió el mismo token (no esperado con jti aleatorio)")
	}
}

func TestLogoutDeniesOldToken(t *testing.T) {
	db := testDB(t)
	cfg := testConfig()
	jm := auth.NewManager(cfg.JWTSecret, cfg.JWTTTLMinutes, auth.NewDenylist())
	h := server.New(cfg, db, jm, services.NewRateCalculator())

	reg := doJSON(t, h, http.MethodPost, "/api/auth/register", map[string]any{
		"name": "Out Man", "email": "out.man@example.com", "password": "password", "password_confirmation": "password",
	}, "")
	var regOut loginResponse
	if err := json.Unmarshal(reg.Body.Bytes(), &regOut); err != nil {
		t.Fatalf("registro inválido: %v", err)
	}

	logout := doJSON(t, h, http.MethodPost, "/api/auth/logout", nil, regOut.Token)
	if logout.Code != http.StatusOK {
		t.Fatalf("logout esperaba 200, got %d", logout.Code)
	}

	me := doJSON(t, h, http.MethodGet, "/api/auth/me", nil, regOut.Token)
	if me.Code != http.StatusUnauthorized {
		t.Fatalf("token tras logout esperaba 401, got %d", me.Code)
	}
}

// S6: la respuesta de forgot-password no debe revelar si el email existe.
func TestForgotPasswordDoesNotEnumerate(t *testing.T) {
	_, h := newRouter(t)
	doJSON(t, h, http.MethodPost, "/api/auth/register", map[string]any{
		"name": "Forgot Man", "email": "forgot.man@example.com", "password": "password", "password_confirmation": "password",
	}, "")

	known := doJSON(t, h, http.MethodPost, "/api/auth/forgot-password", map[string]any{
		"email": "forgot.man@example.com",
	}, "")
	unknown := doJSON(t, h, http.MethodPost, "/api/auth/forgot-password", map[string]any{
		"email": "noexiste@example.com",
	}, "")

	if known.Code != http.StatusOK || unknown.Code != http.StatusOK {
		t.Fatalf("ambos deben ser 200, got %d y %d", known.Code, unknown.Code)
	}
	if known.Body.String() != unknown.Body.String() {
		t.Fatalf("respuesta distinta revela existencia: %q vs %q",
			known.Body.String(), unknown.Body.String())
	}
	if !strings.Contains(known.Body.String(), "Si el correo está registrado") {
		t.Fatalf("mensaje genérico esperado: %s", known.Body.String())
	}
}

func TestAuthRateLimiter(t *testing.T) {
	// Con límite 2/min en auth: 3 logins deben activar 429.
	db := testDB(t)
	cfg := testConfig()
	cfg.AuthRateLimitPerMinute = 2
	jm := auth.NewManager(cfg.JWTSecret, cfg.JWTTTLMinutes, nil)
	h := server.New(cfg, db, jm, services.NewRateCalculator())

	for i := 0; i < 2; i++ {
		rec := doJSON(t, h, http.MethodPost, "/api/auth/login", map[string]any{
			"email": "nobody@example.com", "password": "x",
		}, "")
		if rec.Code != http.StatusUnauthorized {
			t.Fatalf("login %d esperaba 401 (credenciales falsas), got %d", i, rec.Code)
		}
	}
	third := doJSON(t, h, http.MethodPost, "/api/auth/login", map[string]any{
		"email": "nobody@example.com", "password": "x",
	}, "")
	if third.Code != http.StatusTooManyRequests {
		t.Fatalf("tercer login esperaba 429, got %d", third.Code)
	}
	if !strings.Contains(third.Body.String(), "Too Many Attempts.") {
		t.Fatalf("mensaje de 429 inesperado: %s", third.Body.String())
	}
	fmt.Println("tests de rate limit completos")
}
