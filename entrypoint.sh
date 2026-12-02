#!/bin/bash
# Entrypoint VPS Wokku (Debian + Web Terminal + Xray):
#   Caddy ($PORT, satu-satunya port publik) -> /vl-*  Xray VLESS-WS  (127.0.0.1:10000)
#                                           -> /tj-*  Xray Trojan-WS (127.0.0.1:10001)
#                                           -> lain   ttyd terminal  (127.0.0.1:8081)
# TLS diterminasi oleh edge Wokku, jadi di dalam container semua HTTP biasa.
# Password root (terminal) dari env ROOT_PASSWORD; identitas Xray bisa
# diatur lewat env XRAY_UUID / VL_PATH / TJ_PATH / NAME, sisanya diacak
# sekali per boot dan ditulis ke /root/links.txt.
PASS="${ROOT_PASSWORD:-root}"
echo "root:${PASS}" | chpasswd

UUID="${XRAY_UUID:-$(cat /proc/sys/kernel/random/uuid)}"
VL_PATH="${VL_PATH:-/vl-$(tr -dc 'a-z0-9' </dev/urandom | head -c 8)}"
TJ_PATH="${TJ_PATH:-/tj-$(tr -dc 'a-z0-9' </dev/urandom | head -c 8)}"
NAME="${NAME:-myproxy}"
PORT="${PORT:-8080}"
LOGDIR=/var/log/xray-stack
mkdir -p /usr/local/etc/xray /etc/caddy "$LOGDIR"

sed -e "s|\$UUID|$UUID|g" -e "s|\$VL_PATH|$VL_PATH|g" -e "s|\$TJ_PATH|$TJ_PATH|g" \
  /opt/stack/xray-config.template.json > /usr/local/etc/xray/config.json
sed -e "s|\$PORT|$PORT|g" -e "s|\$VL_PATH|$VL_PATH|g" -e "s|\$TJ_PATH|$TJ_PATH|g" \
  /opt/stack/Caddyfile.template > /etc/caddy/Caddyfile

enc() { printf '%s' "$1" | sed 's#/#%2F#g'; }
cat > /root/links.txt <<EOF
Server : __HOST__
UUID   : $UUID
vless://$UUID@__HOST__:443?type=ws&host=__HOST__&path=$(enc "$VL_PATH")&security=tls&encryption=none&sni=__HOST__#$NAME-vless
trojan://$UUID@__HOST__:443?type=ws&host=__HOST__&path=$(enc "$TJ_PATH")&security=tls&sni=__HOST__#$NAME-trojan
EOF

start_xray() { XRAY_LOCATION_ASSET=/usr/local/share/xray /usr/local/bin/xray run -config /usr/local/etc/xray/config.json >>"$LOGDIR/xray.log" 2>&1 & XRAY_PID=$!; }
start_caddy() { /usr/local/bin/caddy run --config /etc/caddy/Caddyfile --adapter caddyfile >>"$LOGDIR/caddy.log" 2>&1 & CADDY_PID=$!; }
start_ttyd() { ttyd -p 8081 -c "root:${PASS}" -W bash >>"$LOGDIR/ttyd.log" 2>&1 & TTYD_PID=$!; }

start_xray; start_caddy; start_ttyd
while true; do
  kill -0 "$XRAY_PID" 2>/dev/null || start_xray
  kill -0 "$CADDY_PID" 2>/dev/null || start_caddy
  kill -0 "$TTYD_PID" 2>/dev/null || start_ttyd
  sleep 10
done
