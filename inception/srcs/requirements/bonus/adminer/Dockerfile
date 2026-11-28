FROM debian:bookworm

# Install PHP, MySQL driver and Adminer.
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
    php-cli \
    php-mysql \
    adminer \
    && rm -rf /var/lib/apt/lists/*

# Create the website directory and Adminer entry point.
RUN mkdir -p /var/www/html && \
    ln -s /usr/share/adminer/adminer.php /var/www/html/index.php

WORKDIR /var/www/html

EXPOSE 8080

# Start PHP's built-in HTTP server in foreground.
CMD ["php", "-S", "0.0.0.0:8080", "-t", "/var/www/html"]