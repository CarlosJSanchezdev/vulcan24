package middleware

import (
	"compress/gzip"
	"mime"
	"net/http"
	"strings"
)

// compressResponseWriter comprime el cuerpo si ely gzip está habilitado.
//
// Detalle importante: WriteHeader hace snapshot de las cabeceras. Si se setea
// Content-Encoding después de que el handler llamó WriteHeader, el servidor
// lo ignora y responde sin compresión. Por eso el wrapper intercepta
// WriteHeader para setear Content-Encoding (y quitar Content-Length, cuyo
// valor correspondería al cuerpo sin comprimir) ANTES del snapshot.
type compressResponseWriter struct {
	http.ResponseWriter
	gz      *gzip.Writer
	enabled bool
	wrote   bool
}

func (w *compressResponseWriter) WriteHeader(status int) {
	if w.wrote {
		return
	}
	w.wrote = true

	// Respuestas sin cuerpo no comprimen de otra forma: 204/304.
	if status == http.StatusNoContent || status == http.StatusNotModified {
		w.enabled = false
	}

	if w.enabled {
		w.Header().Del("Content-Length")
		w.Header().Set("Content-Encoding", "gzip")
	}
	w.ResponseWriter.WriteHeader(status)
}

func (w *compressResponseWriter) Write(b []byte) (int, error) {
	if !w.wrote {
		w.WriteHeader(http.StatusOK)
	}
	if w.enabled {
		return w.gz.Write(b)
	}
	return w.ResponseWriter.Write(b)
}

// flush cierra el stream gzip al terminar el handler (queda vacío sin daño si
// terminó deshabilitado).
func (w *compressResponseWriter) flush() {
	if !w.enabled || w.gz == nil {
		return
	}
	_ = w.gz.Close()
	w.ResponseWriter.(http.Flusher).Flush()
}

// Compress comprime respuestas con gzip si el cliente lo anuncia.
// Paridad con CompressResponse de Laravel (gzip; br y deflate quedan
// para una optimización posterior). Nunca comprime imágenes/video.
func Compress(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		ct := r.Header.Get("Content-Type")
		if mt, _, _ := mime.ParseMediaType(ct); strings.HasPrefix(mt, "image/") || strings.HasPrefix(mt, "video/") {
			next.ServeHTTP(w, r)
			return
		}

		acceptsGzip := strings.Contains(r.Header.Get("Accept-Encoding"), "gzip")
		w.Header().Set("Vary", "Accept-Encoding")

		cw := &compressResponseWriter{ResponseWriter: w}
		if acceptsGzip {
			cw.enabled = true
			cw.gz = gzip.NewWriter(w)
		}

		next.ServeHTTP(cw, r)
		cw.flush()
	})
}
