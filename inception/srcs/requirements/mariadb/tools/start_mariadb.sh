#!/bin/sh

set -eu

DATA_DIR="/var/lib/mysql"
SOCKET="/run/mysqld/mysqld.sock"

mkdir -p "$DATA_DIR" /run/mysqld
chown mysql:mysql "$DATA_DIR" /run/mysqld

DB_PASSWORD="$(cat /run/secrets/db_password)"

if [ -z "$DB_PASSWORD" ]; then
    echo "ERROR: Database password is empty!" >&2
    exit 1
fi

case "$DB_PASSWORD" in
    *[!a-zA-Z0-9_@%+=.,:-]*)
        echo "ERROR: Password contains unsupported characters" >&2
        exit 1
        ;;
esac

ATTEMPT=0
MAX_ATTEMPTS=30

echo "checking mariadb data directory: $DATA_DIR..."

if [ ! -d "$DATA_DIR/mysql" ]; then
    echo "FIRST START - initializing mariadb"

    if [ -n "$(ls -A "$DATA_DIR")" ]; then
        echo "ERROR: Data directory is not empty!" >&2
        exit 1
    fi

    mariadb-install-db --user=mysql --datadir="$DATA_DIR" --auth-root-authentication-method=socket
fi

echo "starting temporary mariadb server..."
TEMP_PID=""

cleanup() {
    if [ -n "${TEMP_PID:-}" ]; then
        echo "Cleaning up temporary MariaDB..."

        mariadb-admin --socket="$SOCKET" -u root shutdown \
            >/dev/null 2>&1 || kill "$TEMP_PID" 2>/dev/null || true

        wait "$TEMP_PID" 2>/dev/null || true
    fi
}
trap cleanup EXIT
trap 'exit 143' TERM
trap 'exit 130' INT

mariadbd --user=mysql --datadir="$DATA_DIR" --socket="$SOCKET" --skip-networking &
TEMP_PID=$!
echo "temporary mariadb server pid: $TEMP_PID"
until mariadb --socket="$SOCKET" -u root \
    -e "SELECT 1;" >/dev/null 2>&1
do
    ATTEMPT=$((ATTEMPT + 1))

    if [ "$ATTEMPT" -ge "$MAX_ATTEMPTS" ]; then
        echo "ERROR: MariaDB failed to start after $MAX_ATTEMPTS attempts" >&2
        exit 1
    fi

    echo "Waiting for MariaDB... ($ATTEMPT/$MAX_ATTEMPTS)"
    sleep 1
done
echo "MariaDB is ready!"

mariadb --socket="$SOCKET" -u root <<SQL
CREATE DATABASE IF NOT EXISTS wordpress;

CREATE USER IF NOT EXISTS 'wpuser'@'%'
    IDENTIFIED BY '$DB_PASSWORD';

ALTER USER 'wpuser'@'%'
    IDENTIFIED BY '$DB_PASSWORD';

GRANT ALL PRIVILEGES ON wordpress.* TO 'wpuser'@'%';
SQL

unset DB_PASSWORD

echo "stopping temporary mariadb server..."
mariadb-admin --socket="$SOCKET" -u root shutdown
wait "$TEMP_PID"
TEMP_PID=""
    
echo "initialization check finished"

echo "Starting MariaDB..."
exec mariadbd \
    --user=mysql \
    --datadir="$DATA_DIR" \
    --socket="$SOCKET" \
    --bind-address=0.0.0.0 \
    --console