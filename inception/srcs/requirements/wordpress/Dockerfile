FROM debian:bookworm

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
    php-fpm \
    php-mysql \
    php-redis \
    php-curl \
    php-gd \
    php-mbstring \
    php-xml \
    php-zip \
    curl \
    ca-certificates \
    mariadb-client \
    && rm -rf /var/lib/apt/lists/*

RUN sed -i 's|^listen = .*|listen = 9000|' \
    /etc/php/8.2/fpm/pool.d/www.conf

RUN curl -fsSL https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar/wp-cli.phar \
    -o /usr/local/bin/wp && \
    chmod +x /usr/local/bin/wp && \
    wp --info

WORKDIR /var/www/html

EXPOSE 9000

COPY tools/start_wordpress.sh /usr/local/bin/start_wordpress.sh

RUN chmod +x /usr/local/bin/start_wordpress.sh

ENTRYPOINT ["/usr/local/bin/start_wordpress.sh"]