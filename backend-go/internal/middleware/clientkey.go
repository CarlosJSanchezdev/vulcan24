package middleware

import "net/http"

// ClientKeyIP devuelve la IP del cliente como clave de rate limiting.
// chi RealIP ya reescribe r.RemoteAddr con X-Forwarded-For cuando procede.
func ClientKeyIP(r *http.Request) string {
	host := r.RemoteAddr
	if i := lastIndex(host, ':'); i > 0 {
		host = host[:i]
	}
	return host
}

func lastIndex(s string, c byte) int {
	for i := len(s) - 1; i >= 0; i-- {
		if s[i] == c {
			return i
		}
	}
	return -1
}
