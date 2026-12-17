#!/usr/bin/env bash
# Persiapan Casemix AI di R430 (sekali jalan, aman diulang).
#   sudo bash /srv/casemix-ai/app/deploy/r430/setup.sh
# Tidak menyentuh XAMPP, antrol, rsu-serenapita, maupun container lain.
set -euo pipefail

DATA=/srv/casemix-ai
APP=$DATA/app
OWNER=${SUDO_USER:-rs-serenapita}
PORT=8310
IP=$(hostname -I | awk '{print $1}')

die() { echo -e "\033[1;31mXX  $*\033[0m"; exit 1; }
step() { echo -e "\n\033[1;32m==> $*\033[0m"; }

[[ $EUID -eq 0 ]] || die "Jalankan dengan sudo."
[[ -f $APP/compose.yaml ]] || die "Kode belum di-clone ke $APP."
command -v docker >/dev/null || die "Docker tidak ditemukan."

if ss -ltn "sport = :$PORT" | grep -q LISTEN && ! docker ps --format '{{.Names}}' | grep -q '^casemix-ai-web'; then
  die "Port $PORT sudah dipakai program lain."
fi

step "Folder data"
install -d -m 750 -o "$OWNER" -g "$OWNER" "$DATA"
install -d -m 750 -o 33 -g 33 "$DATA/storage"
install -d -m 700 "$DATA/mysql" "$DATA/backups"

step "Kata sandi MySQL (mysql.env)"
if [[ ! -f $DATA/mysql.env ]]; then
  R=$(openssl rand -hex 20); P=$(openssl rand -hex 20)
  printf 'MYSQL_ROOT_PASSWORD=%s\nMYSQL_DATABASE=casemix_ai\nMYSQL_USER=casemix\nMYSQL_PASSWORD=%s\n' "$R" "$P" > "$DATA/mysql.env"
  echo "Dibuat."
else
  echo "Sudah ada, tidak diubah."
fi
chown "$OWNER":"$OWNER" "$DATA/mysql.env"; chmod 600 "$DATA/mysql.env"
DBPASS=$(grep '^MYSQL_PASSWORD=' "$DATA/mysql.env" | cut -d= -f2-)

step "File .env aplikasi (app.env)"
if [[ ! -f $DATA/app.env ]]; then
  cat > "$DATA/app.env" <<ENV
APP_NAME="Casemix AI"
APP_ENV=production
APP_KEY=base64:$(openssl rand -base64 32)
APP_DEBUG=false
APP_URL=http://$IP:$PORT
APP_LOCALE=id
APP_FALLBACK_LOCALE=id
APP_FAKER_LOCALE=id_ID
APP_TIMEZONE=Asia/Jakarta

LOG_CHANNEL=daily
LOG_LEVEL=warning

DB_CONNECTION=mysql
DB_HOST=mysql
DB_PORT=3306
DB_DATABASE=casemix_ai
DB_USERNAME=casemix
DB_PASSWORD=$DBPASS

SESSION_DRIVER=database
SESSION_LIFETIME=120
SESSION_ENCRYPT=true
QUEUE_CONNECTION=database
DB_QUEUE_RETRY_AFTER=1900
CACHE_STORE=database
FILESYSTEM_DISK=local

CASEMIX_APP_NAME="Casemix AI"
CASEMIX_HOSPITAL_NAME="RS Serena Pita"
CASEMIX_AI_QUEUE=ai
PDFTOPPM_BINARY=/usr/bin/pdftoppm

SIMRS_FTP_HOST=192.168.3.120
SIMRS_FTP_PORT=21
SIMRS_FTP_USERNAME=serenapita
SIMRS_FTP_PASSWORD=ISI_KATA_SANDI_FTP
SIMRS_FTP_SSL=false
SIMRS_FTP_PASSIVE=true
SIMRS_FTP_PATH=/ftp/data/
SIMRS_FTP_PATH_RIWAYAT=/ftp/riwayat_pasien/
SIMRS_FTP_MAX_FILES=60
ENV
  echo "Dibuat. Isi SIMRS_FTP_PASSWORD sebelum memakai impor."
else
  echo "Sudah ada, tidak diubah."
fi
chown "$OWNER":33 "$DATA/app.env"; chmod 640 "$DATA/app.env"

step "Skrip deploy dan backup"
install -m 755 "$APP/deploy/r430/deploy-casemix.sh" /usr/local/bin/deploy-casemix.sh
install -m 755 "$APP/deploy/r430/backup-casemix.sh" /usr/local/bin/backup-casemix.sh
cp "$APP/deploy/r430/casemix-backup.service" "$APP/deploy/r430/casemix-backup.timer" /etc/systemd/system/
systemctl daemon-reload
systemctl enable --now casemix-backup.timer

step "Izin Docker untuk $OWNER (dipakai runner GitHub)"
if id -nG "$OWNER" | grep -qw docker; then echo "Sudah di grup docker."; else usermod -aG docker "$OWNER"; echo "Ditambahkan ke grup docker: keluar lalu masuk SSH lagi."; fi

step "Build dan jalankan container (beberapa menit untuk pertama kali)"
cd "$APP"
docker compose build --pull
docker compose up -d --remove-orphans
docker compose ps

echo
step "Selesai"
echo "Buka: http://$IP:$PORT/masuk"
echo "Log aplikasi: docker compose -f $APP/compose.yaml logs -f app"
