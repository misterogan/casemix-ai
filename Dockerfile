# Casemix AI: image produksi (PHP 8.4-FPM) dan image nginx.
# Dipakai oleh compose.yaml. Build: docker compose build

# 1. Paket PHP (composer)
FROM composer:2 AS vendor
WORKDIR /app
COPY composer.json composer.lock ./
RUN composer install --no-dev --no-scripts --no-autoloader --prefer-dist --no-interaction --no-progress --ignore-platform-reqs

# 2. Tampilan (Vite + Tailwind)
FROM node:22-bookworm-slim AS assets
WORKDIR /app
COPY package.json package-lock.json vite.config.js ./
RUN npm ci --no-audit --no-fund
COPY resources ./resources
COPY --from=vendor /app/vendor ./vendor
RUN npm run build

# 3. Aplikasi (PHP-FPM); juga dipakai worker antrean
FROM php:8.4-fpm-bookworm AS app
COPY --from=mlocati/php-extension-installer:2 /usr/bin/install-php-extensions /usr/local/bin/
RUN install-php-extensions pdo_mysql intl zip ftp bcmath opcache pcntl \
 && apt-get update && apt-get install -y --no-install-recommends poppler-utils \
 && rm -rf /var/lib/apt/lists/*
COPY --from=composer:2 /usr/bin/composer /usr/bin/composer
COPY docker/php.ini /usr/local/etc/php/conf.d/zz-casemix.ini
COPY docker/fpm.conf /usr/local/etc/php-fpm.d/zz-casemix.conf
WORKDIR /var/www/html
COPY --from=vendor /app/vendor ./vendor
COPY . .
COPY --from=assets /app/public/build ./public/build
RUN composer dump-autoload --optimize --no-dev --no-scripts \
 && rm -f .env && mkdir -p storage bootstrap/cache \
 && chown -R www-data:www-data storage bootstrap/cache
COPY docker/entrypoint.sh /usr/local/bin/casemix-entrypoint
RUN chmod +x /usr/local/bin/casemix-entrypoint
ENV TZ=Asia/Jakarta HOME=/tmp
ENTRYPOINT ["casemix-entrypoint"]

# 4. Web (nginx) dengan file statis dari image aplikasi
FROM nginx:1.27-alpine AS web
COPY docker/nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=app /var/www/html/public /var/www/html/public
