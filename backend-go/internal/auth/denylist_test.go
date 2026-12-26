package auth_test

import (
	"bufio"
	"fmt"
	"io"
	"net"
	"strconv"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/roadassist/backend/internal/auth"
)

func TestMemoryDenylistBlocksUntilExpiry(t *testing.T) {
	d := auth.NewDenylist()

	d.Block("jti-1", time.Now().Add(time.Minute))
	if !d.Blocked("jti-1") {
		t.Fatal("jti-1 debe estar bloqueado")
	}
	if d.Blocked("jti-otro") {
		t.Fatal("un jti no bloqueado no debe estarlo")
	}
	if d.Blocked("") {
		t.Fatal("jti vacío no debe considerarse bloqueado")
	}

	d.Block("jti-2", time.Now().Add(-time.Second))
	if d.Blocked("jti-2") {
		t.Fatal("un jti con expiración pasada no debe bloquear")
	}
}

// fakeRedis es un servidor RESP mínimo para probar el cliente sin depender de
// un Redis real: PING, SET <k> 1 EX <n> y EXISTS <k>.
type fakeRedis struct {
	ln   net.Listener
	mu   sync.Mutex
	keys map[string]bool
}

func startFakeRedis(t *testing.T) *fakeRedis {
	t.Helper()
	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatalf("listen: %v", err)
	}
	f := &fakeRedis{ln: ln, keys: map[string]bool{}}
	go f.serve()
	t.Cleanup(func() { _ = ln.Close() })
	return f
}

func (f *fakeRedis) Addr() string { return f.ln.Addr().String() }

func (f *fakeRedis) serve() {
	for {
		conn, err := f.ln.Accept()
		if err != nil {
			return
		}
		go f.handle(conn)
	}
}

func (f *fakeRedis) handle(conn net.Conn) {
	defer conn.Close()
	rd := bufio.NewReader(conn)
	for {
		args, err := readCommand(rd)
		if err != nil {
			return
		}
		if len(args) == 0 {
			continue
		}
		switch strings.ToUpper(args[0]) {
		case "PING":
			_, _ = conn.Write([]byte("+PONG\r\n"))
		case "SET":
			f.mu.Lock()
			f.keys[args[1]] = true
			f.mu.Unlock()
			_, _ = conn.Write([]byte("+OK\r\n"))
		case "EXISTS":
			f.mu.Lock()
			found := f.keys[args[1]]
			f.mu.Unlock()
			if found {
				_, _ = conn.Write([]byte(":1\r\n"))
			} else {
				_, _ = conn.Write([]byte(":0\r\n"))
			}
		default:
			_, _ = conn.Write([]byte("-ERR comando no soportado\r\n"))
		}
	}
}

func readCommand(rd *bufio.Reader) ([]string, error) {
	line, err := rd.ReadString('\n')
	if err != nil {
		return nil, err
	}
	line = strings.TrimRight(line, "\r\n")
	if len(line) == 0 || line[0] != '*' {
		return nil, fmt.Errorf("esperaba array RESP, got %q", line)
	}
	n, err := strconv.Atoi(line[1:])
	if err != nil {
		return nil, err
	}
	args := make([]string, 0, n)
	for i := 0; i < n; i++ {
		sz, err := rd.ReadString('\n')
		if err != nil {
			return nil, err
		}
		sz = strings.TrimRight(sz, "\r\n")
		if len(sz) == 0 || sz[0] != '$' {
			return nil, fmt.Errorf("esperaba bulk RESP, got %q", sz)
		}
		length, err := strconv.Atoi(sz[1:])
		if err != nil {
			return nil, err
		}
		buf := make([]byte, length+2)
		if _, err := io.ReadFull(rd, buf); err != nil {
			return nil, err
		}
		args = append(args, string(buf[:length]))
	}
	return args, nil
}

func TestRedisDenylistBlockAndCheck(t *testing.T) {
	f := startFakeRedis(t)
	d := auth.NewRedisDenylist(f.Addr())
	t.Cleanup(func() { _ = d.Close() })

	if err := d.Ping(); err != nil {
		t.Fatalf("ping: %v", err)
	}
	d.Block("jti-redis", time.Now().Add(time.Minute))
	if !d.Blocked("jti-redis") {
		t.Fatal("jti-redis debe estar bloqueado en Redis")
	}
	if d.Blocked("jti-otro") {
		t.Fatal("jti-otro no debe estar bloqueado")
	}
}

// Si Redis está caído, la consulta falla abierto (no bloquea la API).
func TestRedisDenylistFailsOpenWhenRedisDown(t *testing.T) {
	d := auth.NewRedisDenylist("127.0.0.1:1")
	if d.Blocked("jti") {
		t.Fatal("con Redis caído Blocked debe devolver false")
	}
}
