FROM debian:bookworm

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
    redis-server \
    && rm -rf /var/lib/apt/lists/*

COPY conf/redis.conf /etc/redis/redis.conf

COPY tools/start_redis.sh /usr/local/bin/start_redis.sh

RUN chmod +x /usr/local/bin/start_redis.sh

USER redis

EXPOSE 6379

ENTRYPOINT ["/usr/local/bin/start_redis.sh"]