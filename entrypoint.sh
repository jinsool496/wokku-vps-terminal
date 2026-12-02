#!/bin/bash
# Set password root dari env ROOT_PASSWORD (diisi panel VPS Cloud Generator
# lewat Wokku config vars), lalu jalankan web terminal (ttyd) di $PORT
# dengan basic-auth root:<password> yang sama.
PASS="${ROOT_PASSWORD:-root}"
echo "root:${PASS}" | chpasswd
exec ttyd -p "${PORT:-8080}" -c "root:${PASS}" -W bash
