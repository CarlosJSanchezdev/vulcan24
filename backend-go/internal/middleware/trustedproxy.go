package middleware

import (
	"net"
	"net/http"
	"strings"
)

// TrustedProxy reescribe RemoteAddr con la IP real del cliente SOLO cuando la
// petición llega de un proxy de confianza (CIDRs en TRUSTED_PROXIES).
//
// Sustituye a `chi/middleware.RealIP`, que confiaba en X-Forwarded-For de
// cualquier origen: un cliente directo podía falsificar la cabecera y evadir el
// rate limit (S5 del informe de seguridad). Con lista vacía no se confía en
// ninguna cabecera (defecto seguro).
func TrustedProxy(cidrs []string) func(http.Handler) http.Handler {
	trusted := make([]*net.IPNet, 0, len(cidrs))
	for _, c := range cidrs {
		if _, ipnet, err := net.ParseCIDR(c); err == nil {
			trusted = append(trusted, ipnet)
		}
	}

	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			if len(trusted) > 0 {
				peer := net.ParseIP(remoteHost(r.RemoteAddr))
				if peer != nil && ipInAny(trusted, peer) {
					if client := clientIPFromHeaders(r, trusted); client != "" {
						r.RemoteAddr = client + ":0"
					}
				}
			}
			next.ServeHTTP(w, r)
		})
	}
}

func remoteHost(addr string) string {
	if host, _, err := net.SplitHostPort(addr); err == nil {
		return host
	}
	return addr
}

func ipInAny(nets []*net.IPNet, ip net.IP) bool {
	for _, n := range nets {
		if n.Contains(ip) {
			return true
		}
	}
	return false
}

// clientIPFromHeaders usa X-Real-IP (lo fija nginx) o, si no, recorre
// X-Forwarded-For de derecha a izquierda saltando los proxies de confianza.
func clientIPFromHeaders(r *http.Request, trusted []*net.IPNet) string {
	if real := strings.TrimSpace(r.Header.Get("X-Real-IP")); real != "" {
		if ip := net.ParseIP(real); ip != nil {
			return real
		}
	}

	xff := strings.TrimSpace(r.Header.Get("X-Forwarded-For"))
	if xff == "" {
		return ""
	}

	parts := strings.Split(xff, ",")
	for i := len(parts) - 1; i >= 0; i-- {
		raw := strings.TrimSpace(parts[i])
		ip := net.ParseIP(raw)
		if ip == nil {
			continue
		}
		if !ipInAny(trusted, ip) {
			return raw
		}
	}
	// Todos los saltos son proxies de confianza: el más lejano es el cliente.
	if first := strings.TrimSpace(parts[0]); first != "" {
		return first
	}
	return ""
}
