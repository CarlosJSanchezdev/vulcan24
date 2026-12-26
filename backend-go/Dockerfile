# syntax=docker/dockerfile:1
# Multi-stage: binario estático final (scratch). Deploy = copiar el binario.

FROM golang:1.27-alpine AS build
WORKDIR /src

COPY go.mod go.sum ./
RUN --mount=type=cache,target=/go/pkg/mod go mod download

COPY . .
RUN --mount=type=cache,target=/go/pkg/mod \
    --mount=type=cache,target=/root/.cache/go-build \
    CGO_ENABLED=0 GOOS=linux go build -trimpath -ldflags="-s -w" -o /out/api ./cmd/api

FROM scratch AS final
COPY --from=build /out/api /api

# scratch no trae CAs: necesario para HTTPS a Wompi/FCM
COPY --from=build /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/

ENV PORT=8001
EXPOSE 8001

# Usuario sin privilegios (uid/gid de distroless nonroot) — S11
USER 65532:65532

ENTRYPOINT ["/api"]
