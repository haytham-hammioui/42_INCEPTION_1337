FROM debian:bookworm

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
    lighttpd \
    && rm -rf /var/lib/apt/lists/*

COPY conf/lighttpd.conf /etc/lighttpd/lighttpd.conf

COPY website/ /var/www/html/

EXPOSE 8080

CMD ["lighttpd", "-D", "-f", "/etc/lighttpd/lighttpd.conf"]