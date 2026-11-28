FROM debian:bookworm

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
    curl \
    tar \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/*

RUN curl -fL https://github.com/portainer/portainer/releases/download/2.33.6/portainer-2.33.6-linux-amd64.tar.gz \
    -o /tmp/portainer.tar.gz && \
    tar -xzf /tmp/portainer.tar.gz \
    -C /usr/local/bin --strip-components=1 && \
    rm /tmp/portainer.tar.gz

EXPOSE 9443

CMD ["/usr/local/bin/portainer"]