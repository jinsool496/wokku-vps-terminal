#!/bin/bash
# install-xray.sh — VLESS + Trojan over WebSocket+TLS — EDISI CONTAINER (Wokku/PaaS)
#
# Adaptasi dari installer VPS biasa. Di container PaaS tidak ada systemd,
# tidak ada port 80/443 publik, dan hanya SATU port ($PORT) yang diteruskan
# ke internet dengan TLS diterminasi oleh edge platform. Karena itu:
#   - Caddy tetap dipakai sebagai mux path, tapi di $PORT dan TANPA ACME
#     (tidak ada Let's Encrypt; sertifikat urusan platform).
#   - Xray diunduh sebagai biner statis (installer resmi butuh systemd).
#   - Proses dijaga oleh loop supervisor shell, bukan systemctl.
#   - Web terminal (ttyd) dipindah ke 127.0.0.1:8081 dan menjadi rute
#     bawaan Caddy, jadi terminal tetap bisa dibuka di URL yang sama.
#
# Jalankan sebagai root di dalam container:
#   DOMAIN=<app>.wokku.app bash install-xray.sh
#
# Variabel: UUID, VL_PATH, TJ_PATH, NAME, PORT (default: $PORT / 8080)

set -eu
NAME="${NAME:-myproxy}"
PORT="${PORT:-8080}"
rand() { tr -dc 'a-z0-9' </dev/urandom | head -c "$1"; }
die() { echo "[!] $*" >&2; exit 1; }

[ "$(id -u)" = "0" ] || die "run as root"
command -v apt-get >/dev/null 2>&1 || die "this script supports Debian/Ubuntu (apt) only"
export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y curl ca-certificates unzip >/dev/null

UUID="${UUID:-$(cat /proc/sys/kernel/random/uuid)}"
VL_PATH="${VL_PATH:-/vl-$(rand 8)}"
TJ_PATH="${TJ_PATH:-/tj-$(rand 8)}"
DOMAIN="${DOMAIN:-localhost}"

OUT=/usr/local/etc/xray
mkdir -p "$OUT" /usr/local/share/xray /etc/caddy /var/log/xray-stack

cat >"$OUT/config.json" <<EOF
{
  "log": { "loglevel": "warning" },
  "inbounds": [
    {
      "tag": "vless-ws",
      "listen": "127.0.0.1",
      "port": 10000,
      "protocol": "vless",
      "settings": { "clients": [ { "id": "$UUID" } ], "decryption": "none" },
      "streamSettings": { "network": "ws", "wsSettings": { "path": "$VL_PATH" } },
      "sniffing": { "enabled": true, "destOverride": ["http", "tls"] }
    },
    {
      "tag": "trojan-ws",
      "listen": "127.0.0.1",
      "port": 10001,
      "protocol": "trojan",
      "settings": { "clients": [ { "password": "$UUID" } ] },
      "streamSettings": { "network": "ws", "wsSettings": { "path": "$TJ_PATH" } },
      "sniffing": { "enabled": true, "destOverride": ["http", "tls"] }
    }
  ],
  "outbounds": [
    { "tag": "direct", "protocol": "freedom" },
    { "tag": "block", "protocol": "blackhole" }
  ],
  "routing": {
    "rules": [ { "type": "field", "ip": ["geoip:private"], "outboundTag": "block" } ]
  }
}
EOF

cat >/etc/caddy/Caddyfile <<EOF
{
	auto_https off
	admin off
}

:$PORT {
	@vl path $VL_PATH
	reverse_proxy @vl 127.0.0.1:10000
	@tj path $TJ_PATH
	reverse_proxy @tj 127.0.0.1:10001
	reverse_proxy 127.0.0.1:8081
}
EOF

echo "[*] memasang Xray (biner resmi XTLS)"
curl -fsSL -o /tmp/xray.zip https://github.com/XTLS/Xray-core/releases/download/v1.8.24/Xray-linux-64.zip
mkdir -p /tmp/xray && unzip -o /tmp/xray.zip -d /tmp/xray >/dev/null
install -m 755 /tmp/xray/xray /usr/local/bin/xray
cp /tmp/xray/geoip.dat /tmp/xray/geosite.dat /usr/local/share/xray/
rm -rf /tmp/xray /tmp/xray.zip

echo "[*] memasang Caddy (biner resmi)"
curl -fsSL -o /tmp/caddy.tar.gz https://github.com/caddyserver/caddy/releases/download/v2.8.4/caddy_2.8.4_linux_amd64.tar.gz
tar -xzf /tmp/caddy.tar.gz -C /tmp caddy
install -m 755 /tmp/caddy /usr/local/bin/caddy
rm -f /tmp/caddy.tar.gz /tmp/caddy

XRAY_LOCATION_ASSET=/usr/local/share/xray /usr/local/bin/xray run -test -config "$OUT/config.json"
/usr/local/bin/caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile

cat >/usr/local/bin/xray-stack-start <<EOF
#!/bin/bash
# (Re)start tumpukan Xray untuk container ini.
pkill -x xray 2>/dev/null || true
pkill -x caddy 2>/dev/null || true
XRAY_LOCATION_ASSET=/usr/local/share/xray nohup /usr/local/bin/xray run -config $OUT/config.json >/var/log/xray-stack/xray.log 2>&1 &
nohup /usr/local/bin/caddy run --config /etc/caddy/Caddyfile --adapter caddyfile >/var/log/xray-stack/caddy.log 2>&1 &
EOF
chmod +x /usr/local/bin/xray-stack-start
echo "[i] Jalankan /usr/local/bin/xray-stack-start SETELAH ttyd dipindah ke 8081"
echo "[i] (di image wokku-vps-terminal hal ini sudah diatur entrypoint.sh)."

enc() { printf '%s' "$1" | sed 's#/#%2F#g'; }
cat <<EOF

==============================================================
 Server : $DOMAIN
 UUID   : $UUID
--------------------------------------------------------------
vless://$UUID@$DOMAIN:443?type=ws&host=$DOMAIN&path=$(enc "$VL_PATH")&security=tls&encryption=none&sni=$DOMAIN#$NAME-vless
trojan://$UUID@$DOMAIN:443?type=ws&host=$DOMAIN&path=$(enc "$TJ_PATH")&security=tls&sni=$DOMAIN#$NAME-trojan
--------------------------------------------------------------
 Check : buka https://$DOMAIN/ (harus tampil web terminal)
 Logs  : /var/log/xray-stack/xray.log, /var/log/xray-stack/caddy.log
==============================================================
EOF
