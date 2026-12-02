FROM debian:12-slim
RUN apt-get update \
    && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
       bash curl ca-certificates unzip \
    && rm -rf /var/lib/apt/lists/*
# ttyd (pinned static binary — paket apt-nya tidak tersedia di debian:12-slim)
RUN curl -fsSL -o /usr/local/bin/ttyd https://github.com/tsl0922/ttyd/releases/download/1.7.7/ttyd.x86_64 \
    && chmod 755 /usr/local/bin/ttyd
# Xray (pinned) + geo data
RUN curl -fsSL -o /tmp/xray.zip https://github.com/XTLS/Xray-core/releases/download/v1.8.24/Xray-linux-64.zip \
    && mkdir -p /tmp/xray /usr/local/share/xray \
    && unzip -o /tmp/xray.zip -d /tmp/xray \
    && install -m 755 /tmp/xray/xray /usr/local/bin/xray \
    && cp /tmp/xray/geoip.dat /tmp/xray/geosite.dat /usr/local/share/xray/ \
    && rm -rf /tmp/xray /tmp/xray.zip
# Caddy (pinned) — dipakai sebagai mux path di $PORT, tanpa ACME
RUN curl -fsSL -o /tmp/caddy.tar.gz https://github.com/caddyserver/caddy/releases/download/v2.8.4/caddy_2.8.4_linux_amd64.tar.gz \
    && tar -xzf /tmp/caddy.tar.gz -C /tmp caddy \
    && install -m 755 /tmp/caddy /usr/local/bin/caddy \
    && rm -f /tmp/caddy.tar.gz /tmp/caddy
COPY stack/ /opt/stack/
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh && mkdir -p /etc/caddy
CMD ["/entrypoint.sh"]
