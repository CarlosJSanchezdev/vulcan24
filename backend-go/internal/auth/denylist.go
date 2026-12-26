package auth

import (
	"sync"
	"time"
)

// Revoker registra y consulta jtis invalidados por logout. Lo implementan la
// versión en memoria (una réplica) y la de Redis (varias réplicas, S15).
type Revoker interface {
	Block(jti string, until time.Time)
	Blocked(jti string) bool
}

// Denylist guarda jtis invalidados por logout hasta su expiración.
// Implementación en memoria por decisión de MVP (instancia única: backend
// es un proceso/backend solo). Al escalar horizontalmente, usar RedisDenylist.
type Denylist struct {
	mu    sync.Mutex
	items map[string]time.Time
}

func NewDenylist() *Denylist {
	d := &Denylist{items: make(map[string]time.Time)}
	go func() {
		t := time.NewTicker(5 * time.Minute)
		defer t.Stop()
		for range t.C {
			now := time.Now()
			d.mu.Lock()
			for jti, exp := range d.items {
				if exp.Before(now) {
					delete(d.items, jti)
				}
			}
			d.mu.Unlock()
		}
	}()
	return d
}

func (d *Denylist) Block(jti string, until time.Time) {
	if jti == "" {
		return
	}
	d.mu.Lock()
	d.items[jti] = until
	d.mu.Unlock()
}

func (d *Denylist) Blocked(jti string) bool {
	d.mu.Lock()
	exp, ok := d.items[jti]
	d.mu.Unlock()
	return ok && exp.After(time.Now())
}
