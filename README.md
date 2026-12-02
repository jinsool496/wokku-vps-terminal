# wokku-vps-terminal

Workload "VPS" untuk Wokku Cloud: image Debian 12 + web terminal
[ttyd](https://tsl0922.github.io/ttyd/) yang dipakai oleh panel
**VPS Cloud Generator**.

- `Dockerfile` — Debian 12 slim + ttyd.
- `entrypoint.sh` — mengisi password `root` dari env `ROOT_PASSWORD`
  (di-set panel lewat Wokku config vars), lalu menjalankan ttyd di
  `$PORT` dengan basic-auth `root:<ROOT_PASSWORD>` dan shell bash
  yang bisa ditulis (`-W`).

Repo ini harus **publik** supaya akun Wokku mana pun bisa
menghubungkannya (`github_connect`) dari panel generator.
