#!/bin/sh
set -eu

WP_DIR="/var/www/html"

echo "Starting WordPress initialization..."

cd "$WP_DIR"

if [ ! -f "$WP_DIR/wp-includes/version.php" ]; then
    echo "WordPress files not found. Downloading..."
    wp core download --path="$WP_DIR" --allow-root
    echo "Setting WordPress file permissions..."
    chown -R www-data:www-data "$WP_DIR"
else
    echo "WordPress files already exist. Skipping download."
fi

if [ ! -f "$WP_DIR/wp-config.php" ]; then
    echo "Creating WordPress configuration..."

    if [ ! -s /run/secrets/db_password ]; then
        echo "ERROR: Database password secret is missing or empty!" >&2
        exit 1
    fi

    wp config create \
        --path="$WP_DIR" \
        --dbname="wordpress" \
        --dbuser="wpuser" \
        --dbhost="mariadb:3306" \
        --dbpass="placeholder" \
        --skip-check \
        --allow-root

    wp config set DB_PASSWORD \
        "trim(file_get_contents('/run/secrets/db_password'))" \
        --raw \
        --path="$WP_DIR" \
        --allow-root

    echo "WordPress configuration created."
fi

echo "Waiting for MariaDB..."

ATTEMPT=0
MAX_ATTEMPTS=30

until wp db check --path="$WP_DIR" --allow-root \
    >/dev/null 2>&1
do
    ATTEMPT=$((ATTEMPT + 1))

    if [ "$ATTEMPT" -ge "$MAX_ATTEMPTS" ]; then
        echo "ERROR: MariaDB is not ready!" >&2
        exit 1
    fi

    echo "Waiting for MariaDB... ($ATTEMPT/$MAX_ATTEMPTS)"
    sleep 2
done

echo "MariaDB connection successful!"

if ! wp core is-installed --path="$WP_DIR" --allow-root; then
    echo "WordPress is not installed. Installing..."

    if [ ! -s /run/secrets/wp_admin_password ]; then
        echo "ERROR: WordPress admin password secret is missing or empty!" >&2
        exit 1
    fi

    wp core install \
        --path="$WP_DIR" \
        --url="$WP_URL" \
        --title="$WP_TITLE" \
        --admin_user="$WP_ADMIN_USER" \
        --admin_email="$WP_ADMIN_EMAIL" \
        --skip-email \
        --allow-root \
        --prompt=admin_password \
        < /run/secrets/wp_admin_password \
        > /dev/null

    echo "WordPress installation completed!"
else
    echo "WordPress is already installed. Skipping installation."
fi

if ! wp user get "$WP_USER" --path="$WP_DIR" --allow-root \
    >/dev/null 2>&1; then

    if [ ! -s /run/secrets/wp_user_password ]; then
        echo "ERROR: WordPress user password secret is missing!" >&2
        exit 1
    fi

    echo "Creating second WordPress user..."

    wp user create "$WP_USER" "$WP_USER_EMAIL" \
        --role=subscriber \
        --path="$WP_DIR" \
        --allow-root \
        --prompt=user_pass \
        < /run/secrets/wp_user_password \
        > /dev/null

    echo "Second WordPress user created!"
else
    echo "Second WordPress user already exists."
fi

mkdir -p /run/php

echo "Starting PHP-FPM..."

# ---------------------------------------
# Redis Object Cache Setup
# ---------------------------------------

echo "Setting up Redis Object Cache..."

WP="/usr/local/bin/wp --path=/var/www/html --allow-root"

# Configure the Redis connection.
$WP config set WP_REDIS_HOST redis
$WP config set WP_REDIS_PORT 6379 --raw

# Install and activate the plugin if necessary.
if ! $WP plugin is-installed redis-cache; then
    echo "Installing Redis plugin..."
    if ! $WP plugin install redis-cache --activate; then
        echo "WARNING: Redis plugin installation failed." >&2
    fi
elif ! $WP plugin is-active redis-cache; then
    echo "Activating Redis plugin..."
    $WP plugin activate redis-cache || true
else
    echo "Redis plugin already active."
fi

# Wait for Redis to become available.
ATTEMPT=0
REDIS_READY=0

while [ "$ATTEMPT" -lt 30 ]; do
    if php -r '
        try {
            $redis = new Redis();
            $redis->connect("redis", 6379, 2);
            exit($redis->ping() ? 0 : 1);
        } catch (Throwable $e) {
            exit(1);
        }
    ' >/dev/null 2>&1; then
        REDIS_READY=1
        break
    fi

    ATTEMPT=$((ATTEMPT + 1))
    echo "Waiting for Redis ($ATTEMPT/30)..."
    sleep 1
done

if [ "$REDIS_READY" -eq 1 ] && $WP plugin is-active redis-cache; then
    echo "Redis connection successful!"

    if $WP redis enable; then
        echo "Redis Object Cache enabled!"
    else
        echo "WARNING: Redis cache enable failed." >&2
    fi
else
    echo "WARNING: Redis cache unavailable; continuing without cache." >&2
fi

echo "Redis setup finished."

echo "Starting PHP-FPM..."

exec php-fpm8.2 -F
