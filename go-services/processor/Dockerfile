# builder stage
FROM golang:1.21-alpine AS builder
WORKDIR /src

# Утилиты для работы с модулями
RUN apk add --no-cache git ca-certificates

# Копируем go.mod/go.sum и скачиваем зависимости (кэшируется)
COPY go.mod go.sum ./
RUN go mod download

# Копируем исходники и собираем
COPY . .
RUN CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build -ldflags='-s -w' -o /bin/processor ./ 

# Финальный минимальный образ
FROM alpine:3.18
RUN apk add --no-cache ca-certificates
COPY --from=builder /bin/processor /bin/processor
USER 1000:1000
ENTRYPOINT ["/bin/processor"]
