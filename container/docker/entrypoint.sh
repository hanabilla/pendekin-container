#!/bin/sh
# Entrypoint container app Pendekin.
# Menjalankan migrasi (dan seeder) sebelum server start, supaya setiap deploy
# langsung punya skema terbaru dan link contoh (demo01) untuk Smoke Test.
set -e

if [ "${RUN_MIGRATIONS:-true}" = "true" ]; then
  echo "[entrypoint] php artisan migrate --force"
  php artisan migrate --force --no-interaction

  if [ "${RUN_SEEDER:-true}" = "true" ]; then
    echo "[entrypoint] php artisan db:seed --force"
    php artisan db:seed --force --no-interaction
  fi
fi

exec "$@"
