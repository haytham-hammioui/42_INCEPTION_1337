FROM debian:bookworm

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
    nginx \
    openssl \
    && rm -rf /var/lib/apt/lists/*

RUN rm -f /etc/nginx/sites-enabled/default

COPY conf/nginx.conf /etc/nginx/conf.d/wordpress.conf

COPY tools/start_nginx.sh /usr/local/bin/start_nginx.sh

RUN chmod +x /usr/local/bin/start_nginx.sh

EXPOSE 443

ENTRYPOINT ["/usr/local/bin/start_nginx.sh"]