# wokku-vps-terminal

Workload "VPS" untuk Wokku Cloud yang dipakai oleh panel
**VPS Cloud Generator**: Debian 12 + web terminal (ttyd) + **Xray**
(VLESS-WS & Trojan-WS), semuanya di belakang satu port publik.

## Arsitektur (satu port, TLS di edge Wokku)

```
internet ──HTTPS──> edge Wokku ──HTTP──> Caddy ($PORT)
                                           ├─ /vl-*  → Xray VLESS-WS  127.0.0.1:10000
                                           ├─ /tj-*  → Xray Trojan-WS 127.0.0.1:10001
                                           └─ lainnya → ttyd terminal  127.0.0.1:8081
```

- `entrypoint.sh` — mengisi password `root` dari env `ROOT_PASSWORD`
  (di-set panel lewat Wokku config vars), me-render konfigurasi Xray &
  Caddy dari template, menulis `/root/links.txt` (UUID + link vless/trojan
  dengan placeholder `__HOST__`), lalu menjalankan dan mengawasi ketiga
  proses. Identitas Xray bisa diatur lewat env `XRAY_UUID`, `VL_PATH`,
  `TJ_PATH`, `NAME`; bila kosong, diacak sekali per boot.
- `stack/` — template `xray-config.template.json` dan `Caddyfile.template`.
- `install-xray.sh` — versi adaptasi-container dari installer Xray klasik
  (tanpa systemd/ACME) untuk pemasangan manual; image ini pada dasarnya
  menjalankan hasil yang sama saat boot.
- Biner dipin: Xray v1.8.24, Caddy v2.8.4 (diunduh saat build image).

Repo ini harus **publik** supaya akun Wokku mana pun bisa
menghubungkannya (`github_connect`) dari panel generator.

<!-- deploy trigger: 2026-12-02 -->
