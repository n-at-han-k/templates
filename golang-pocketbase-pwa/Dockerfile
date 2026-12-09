# syntax=docker/dockerfile:1

# ---- build stage ----------------------------------------------------------
# PocketBase is pure Go (modernc.org/sqlite), so we can produce a fully static
# binary with CGO disabled and ship it in a distroless image.
FROM golang:1.27 AS build
WORKDIR /app

# Cache the module downloads separately from the source.
COPY go.mod go.sum ./
RUN go mod download

COPY cmd ./cmd
RUN mkdir -p /out/pb_data \
    && CGO_ENABLED=0 GOOS=linux go build \
        -trimpath \
        -ldflags="-s -w" \
        -o /out/pocketbase ./cmd

# ---- runtime stage --------------------------------------------------------
# Distroless: no shell, no package manager, just the binary + CA certs.
FROM gcr.io/distroless/static-debian12:nonroot

# PocketBase stores its SQLite databases and uploads under ./pb_data, so run
# from a directory we own and pre-create pb_data with the nonroot uid.
WORKDIR /pb
COPY --from=build --chown=nonroot:nonroot /out/pocketbase /usr/local/bin/pocketbase
COPY --from=build --chown=nonroot:nonroot /out/pb_data /pb/pb_data

EXPOSE 8090
ENTRYPOINT ["/usr/local/bin/pocketbase"]
CMD ["serve", "--http=0.0.0.0:8090"]
