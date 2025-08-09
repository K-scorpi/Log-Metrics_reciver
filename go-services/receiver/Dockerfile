FROM golang:1.21-alpine AS builder
WORKDIR /src
COPY . .
RUN apk add --no-cache git
RUN go build -o /bin/receiver ./

FROM alpine:3.18
COPY --from=builder /bin/receiver /bin/receiver
ENTRYPOINT ["/bin/receiver"]