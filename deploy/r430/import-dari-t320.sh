#!/usr/bin/env bash
# Impor data Casemix AI dari T320 ke R430.
#   sudo bash /srv/casemix-ai/app/deploy/r430/import-dari-t320.sh ~/casemix-db.sql.gz ~/casemix-berkas.tar.gz
# MENGHAPUS isi database dan berkas Casemix AI di R430, lalu menggantinya dengan data T320.
set -euo pipefail
DB=${1:?Berikan path file dump database (.sql.gz)}
FILES=${2:?Berikan path file arsip berkas (.tar.gz)}
DATA=/srv/casemix-ai
[[ $EUID -eq 0 ]] || { echo "Jalankan dengan sudo."; exit 1; }
[[ -f $DB && -f $FILES ]] || { echo "File dump atau arsip tidak ditemukan."; exit 1; }
gzip -t "$DB" && gzip -t "$FILES" || { echo "File rusak atau tidak lengkap."; exit 1; }

cd "$DATA/app"
echo "==> Menghentikan aplikasi"
docker compose stop web queue app
docker compose up -d --wait mysql

echo "==> Mengganti database"
docker compose exec -T mysql sh -c 'mysql -uroot -p"$MYSQL_ROOT_PASSWORD" -e "DROP DATABASE IF EXISTS casemix_ai; CREATE DATABASE casemix_ai CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci; GRANT ALL PRIVILEGES ON casemix_ai.* TO \`casemix\`@\`%\`; FLUSH PRIVILEGES;"'
gunzip -c "$DB" | docker compose exec -T mysql sh -c 'mysql -uroot -p"$MYSQL_ROOT_PASSWORD" casemix_ai'

echo "==> Mengganti berkas"
rm -rf "$DATA/storage/app/private"
mkdir -p "$DATA/storage/app"
tar -xzf "$FILES" -C "$DATA/storage/app"
chown -R 33:33 "$DATA/storage"

echo "==> Menyalakan aplikasi"
docker compose up -d --force-recreate app queue web

echo "==> Jumlah data di R430"
docker compose exec -T mysql sh -c 'mysql -uroot -p"$MYSQL_ROOT_PASSWORD" -t casemix_ai -e "SELECT (SELECT COUNT(*) FROM users) AS pengguna, (SELECT COUNT(*) FROM claims) AS berkas, (SELECT COUNT(*) FROM claim_documents) AS dokumen, (SELECT COUNT(*) FROM audit_logs) AS audit;"'
echo "Jumlah file berkas: $(find "$DATA/storage/app/private" -type f | wc -l)"
