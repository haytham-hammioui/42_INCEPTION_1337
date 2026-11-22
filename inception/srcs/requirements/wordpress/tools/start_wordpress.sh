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

exec php-fpm8.2 -F
