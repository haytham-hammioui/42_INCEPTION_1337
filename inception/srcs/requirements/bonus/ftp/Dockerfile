FROM debian:bookworm

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
    vsftpd \
    openssl \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/*

RUN mkdir -p /var/run/vsftpd/empty && \
    chmod 755 /var/run/vsftpd/empty

COPY conf/vsftpd.conf /etc/vsftpd.conf

COPY tools/start_ftp.sh /usr/local/bin/start_ftp.sh

RUN chmod +x /usr/local/bin/start_ftp.sh

EXPOSE 21 21100-21110

ENTRYPOINT ["/usr/local/bin/start_ftp.sh"]