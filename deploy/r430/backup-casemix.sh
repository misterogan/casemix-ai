#!/usr/bin/env bash
# Backup harian Casemix AI di R430 -> /usr/local/bin/backup-casemix.sh
# Salin juga folder DEST ke NAS/server backup RS: backup di disk yang sama tidak melindungi dari kerusakan disk.
set -euo pipefail
DATA=/srv/casemix-ai
DEST=$DATA/backups
KEEP_DAYS=14
STAMP=$(date +%F-%H%M)
umask 077
cd "$DATA/app"
docker compose exec -T mysql sh -c 'mysqldump --single-transaction --quick --routines --no-tablespaces -uroot -p"$MYSQL_ROOT_PASSWORD" casemix_ai' | gzip > "$DEST/db-$STAMP.sql.gz"
tar -czf "$DEST/berkas-$STAMP.tar.gz" -C "$DATA/storage/app" private
cp "$DATA/app.env" "$DEST/env-$STAMP"
find "$DEST" -type f -mtime +"$KEEP_DAYS" -delete
echo "Backup selesai: $DEST (*-$STAMP)"
