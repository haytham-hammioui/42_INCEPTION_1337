FROM debian:bookworm

RUN apt-get update && \
    apt-get install -y --no-install-recommends mariadb-server && \
    rm -rf /var/lib/apt/lists/*

COPY tools/start_mariadb.sh /usr/local/bin/start_mariadb.sh

RUN chmod +x /usr/local/bin/start_mariadb.sh

EXPOSE 3306

ENTRYPOINT ["/usr/local/bin/start_mariadb.sh"]