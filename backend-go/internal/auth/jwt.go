package auth

import (
	"crypto/rand"
	"encoding/hex"
	"errors"
	"fmt"
	"time"

	"github.com/golang-jwt/jwt/v5"
)

// CookieName es el nombre de la cookie HttpOnly con el JWT del frontend web (S10).
const CookieName = "ra_token"

var (
	ErrInvalidToken = errors.New("token inválido")
	ErrDenylisted   = errors.New("token invalidado (logout)")
)

// Claims replica las estándar de tymon/jwt-auth sub+iat+nbf+exp+jti+iss y
// agrega el claim custom `role` (User::getJWTCustomClaims()).
// El rol del claim es informativo: la autoridad (middleware/role) lee la DB.
type Claims struct {
	jwt.RegisteredClaims
	Role string `json:"role"`
}

// Manager emite y parsea JWT HS256.
type Manager struct {
	secret []byte
	ttl    time.Duration
	issuer string
	deny   Revoker
}

func NewManager(secret string, ttl time.Duration, deny Revoker) *Manager {
	return &Manager{
		secret: []byte(secret),
		ttl:    ttl,
		issuer: "roadassist",
		deny:   deny,
	}
}

func (m *Manager) TTL() time.Duration { return m.ttl }

// randomJti genera un id único de token; tymon usa Str::random(32).
func randomJti() (string, error) {
	b := make([]byte, 16)
	if _, err := rand.Read(b); err != nil {
		return "", err
	}
	return hex.EncodeToString(b), nil
}

// Issue firmas claims fresh (lookup del rol en DB antes de llamar).
// Devuelve el token serializado y su jti (para logout/denylist).
func (m *Manager) Issue(userID int64, role string) (token, jti string, err error) {
	jti, err = randomJti()
	if err != nil {
		return "", "", fmt.Errorf("generando jti: %w", err)
	}
	now := time.Now().UTC()
	claims := Claims{
		RegisteredClaims: jwt.RegisteredClaims{
			Issuer:    m.issuer,
			Subject:   fmt.Sprintf("%d", userID),
			IssuedAt:  jwt.NewNumericDate(now),
			NotBefore: jwt.NewNumericDate(now),
			ExpiresAt: jwt.NewNumericDate(now.Add(m.ttl)),
			ID:        jti,
		},
		Role: role,
	}
	token, err = jwt.NewWithClaims(jwt.SigningMethodHS256, claims).SignedString(m.secret)
	if err != nil {
		return "", "", fmt.Errorf("firmando token: %w", err)
	}
	return token, jti, nil
}

// Parse valida firma/tiempos y comprueba denylist. Devuelve claims.
func (m *Manager) Parse(rawToken string) (*Claims, error) {
	parsed, err := jwt.ParseWithClaims(rawToken, &Claims{}, func(*jwt.Token) (any, error) {
		return m.secret, nil
	}, jwt.WithValidMethods([]string{jwt.SigningMethodHS256.Alg()}))
	if err != nil || !parsed.Valid {
		return nil, ErrInvalidToken
	}
	claims, ok := parsed.Claims.(*Claims)
	if !ok {
		return nil, ErrInvalidToken
	}
	if m.deny != nil && claims.ID != "" && m.deny.Blocked(claims.ID) {
		return nil, ErrDenylisted
	}
	return claims, nil
}

// Deny invalida un jti hasta `until` (logout). Paridad con JWTAuth::invalidate.
func (m *Manager) Deny(jti string, until time.Time) {
	if m.deny != nil {
		m.deny.Block(jti, until)
	}
}
