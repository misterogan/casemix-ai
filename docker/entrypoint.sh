#!/bin/sh
# Dijalankan setiap container app/queue menyala.
set -e
cd /var/www/html
mkdir -p storage/app/private storage/framework/cache/data storage/framework/sessions storage/framework/views storage/logs
chown -R www-data:www-data storage bootstrap/cache
as_web() { runuser -u www-data -- "$@"; }

as_web php artisan package:discover >/dev/null
as_web php artisan config:cache >/dev/null
as_web php artisan route:cache >/dev/null
as_web php artisan view:cache >/dev/null

if [ "$ROLE" = "queue" ]; then
  exec runuser -u www-data -- php artisan queue:work database --queue=ai,default --timeout=1800 --tries=1 --sleep=3 --max-time=3600
fi

as_web php artisan migrate --force
exec php-fpm
