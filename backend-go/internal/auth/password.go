package auth

import (
	"fmt"

	"golang.org/x/crypto/bcrypt"
)

// Cost mínimo de bcrypt: bcrypt clampa arriba; cost menor a 4 no existe.
func Hash(password string, rounds int) (string, error) {
	if rounds < 4 {
		rounds = 4
	}
	if rounds > 31 {
		rounds = 31
	}
	h, err := bcrypt.GenerateFromPassword([]byte(password), rounds)
	if err != nil {
		return "", fmt.Errorf("hasheando password: %w", err)
	}
	return string(h), nil
}

func Verify(hash, password string) bool {
	return bcrypt.CompareHashAndPassword([]byte(hash), []byte(password)) == nil
}
