#!/usr/bin/env bash
# Deploy Casemix AI di R430 -> /usr/local/bin/deploy-casemix.sh
# Dipanggil GitHub Actions self-hosted runner (label: casemix) setiap push ke main.
set -euo pipefail
cd /srv/casemix-ai/app
git fetch origin main
git reset --hard origin/main
docker compose build --pull
docker compose up -d --remove-orphans
docker image prune -f >/dev/null || true
echo "Deploy selesai: $(git log -1 --format='%h %s')"
