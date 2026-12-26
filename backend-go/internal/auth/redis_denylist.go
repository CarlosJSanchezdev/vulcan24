package auth

import (
	"bufio"
	"errors"
	"fmt"
	"io"
	"log/slog"
	"net"
	"strconv"
	"strings"
	"sync"
	"time"
)

const redisDialTimeout = 500 * time.Millisecond

// RedisDenylist implementa Revoker sobre Redis con un cliente RESP mínimo
// (SET/EXISTS/PING). Permite que el logout invalide tokens en todas las
// réplicas (S15 del informe de seguridad).
//
// Si Redis no responde se falla ABIERTO para no tumbar la API: el token se
// acepta y el logout puede quedar sin efecto mientras dure la caída.
type RedisDenylist struct {
	addr   string
	prefix string

	mu   sync.Mutex
	conn net.Conn
	rd   *bufio.Reader
}

func NewRedisDenylist(addr string) *RedisDenylist {
	return &RedisDenylist{addr: addr, prefix: "auth:denylist:"}
}

func (d *RedisDenylist) key(jti string) string { return d.prefix + jti }

// Block invalida el jti hasta `until` (TTL en Redis = tiempo restante).
func (d *RedisDenylist) Block(jti string, until time.Time) {
	if jti == "" {
		return
	}
	ttl := time.Until(until)
	if ttl <= 0 {
		return
	}
	seconds := int(ttl.Seconds())
	if seconds < 1 {
		seconds = 1
	}
	if _, err := d.do("SET", d.key(jti), "1", "EX", strconv.Itoa(seconds)); err != nil {
		slog.Warn("denylist: no se pudo bloquear jti en Redis", "error", err)
	}
}

// Blocked indica si el jti está invalidado. Falla abierto si Redis no responde.
func (d *RedisDenylist) Blocked(jti string) bool {
	if jti == "" {
		return false
	}
	resp, err := d.do("EXISTS", d.key(jti))
	if err != nil {
		slog.Warn("denylist: no se pudo consultar Redis", "error", err)
		return false
	}
	return strings.TrimSpace(resp) == "1"
}

// Ping comprueba la conectividad (health/diagnóstico).
func (d *RedisDenylist) Ping() error {
	_, err := d.do("PING")
	return err
}

// Close cierra la conexión persistente.
func (d *RedisDenylist) Close() error {
	d.mu.Lock()
	defer d.mu.Unlock()
	d.closeLocked()
	return nil
}

func (d *RedisDenylist) do(args ...string) (string, error) {
	d.mu.Lock()
	defer d.mu.Unlock()

	if d.conn == nil {
		conn, err := net.DialTimeout("tcp", d.addr, redisDialTimeout)
		if err != nil {
			return "", fmt.Errorf("conectando a Redis: %w", err)
		}
		d.conn = conn
		d.rd = bufio.NewReader(conn)
	}

	if err := writeRESP(d.conn, args); err != nil {
		d.closeLocked()
		return "", fmt.Errorf("escribiendo comando: %w", err)
	}
	resp, err := readRESP(d.rd)
	if err != nil {
		d.closeLocked()
		return "", fmt.Errorf("leyendo respuesta: %w", err)
	}
	return resp, nil
}

func (d *RedisDenylist) closeLocked() {
	if d.conn != nil {
		_ = d.conn.Close()
		d.conn = nil
		d.rd = nil
	}
}

func writeRESP(w io.Writer, args []string) error {
	var b strings.Builder
	fmt.Fprintf(&b, "*%d\r\n", len(args))
	for _, arg := range args {
		fmt.Fprintf(&b, "$%d\r\n%s\r\n", len(arg), arg)
	}
	_, err := io.WriteString(w, b.String())
	return err
}

func readRESP(r *bufio.Reader) (string, error) {
	line, err := r.ReadString('\n')
	if err != nil {
		return "", err
	}
	line = strings.TrimRight(line, "\r\n")
	if line == "" {
		return "", errors.New("respuesta RESP vacía")
	}
	switch line[0] {
	case '+', ':':
		return line[1:], nil
	case '-':
		return "", errors.New(line[1:])
	case '$':
		n, err := strconv.Atoi(line[1:])
		if err != nil {
			return "", fmt.Errorf("longitud RESP inválida: %w", err)
		}
		if n < 0 {
			return "", nil
		}
		buf := make([]byte, n+2)
		if _, err := io.ReadFull(r, buf); err != nil {
			return "", err
		}
		return string(buf[:n]), nil
	default:
		return "", fmt.Errorf("tipo RESP desconocido: %q", line[:1])
	}
}
