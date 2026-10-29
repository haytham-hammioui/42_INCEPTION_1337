#!/bin/sh
set -eu

SSL_DIR="/etc/nginx/ssl"

mkdir -p "$SSL_DIR"

if [ ! -f "$SSL_DIR/nginx.crt" ] || [ ! -f "$SSL_DIR/nginx.key" ]; then
    echo "Generating self-signed TLS certificate..."

    openssl req -x509 -nodes \
        -newkey rsa:2048 \
        -keyout "$SSL_DIR/nginx.key" \
        -out "$SSL_DIR/nginx.crt" \
        -days 365 \
        -subj "/CN=hhammiou.42.fr" \
        -addext "subjectAltName=DNS:hhammiou.42.fr"

    chmod 600 "$SSL_DIR/nginx.key"
    chmod 644 "$SSL_DIR/nginx.crt"
fi

echo "Starting NGINX..."

exec nginx -g 'daemon off;'