FROM debian:bookworm-slim

RUN apt-get update && apt-get install -y \
    curl \
    iproute2 \
    iptables \
    supervisor \
    tayga \
    unbound \
    wireguard-tools \
    && apt-get clean

COPY supervisord.conf /etc/supervisor/conf.d/supervisord.conf
COPY entrypoint.sh /entrypoint.sh
COPY tayga.conf /etc/tayga.conf
COPY unbound.conf /etc/unbound/unbound.conf

RUN chmod +x /entrypoint.sh

EXPOSE 51820/udp

ENTRYPOINT ["/entrypoint.sh"]
