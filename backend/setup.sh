#!/usr/bin/env bash
# ClearKarat backend setup (macOS / Linux). Needs PHP 8.2+ and Composer.
# Fetches the Laravel 12 skeleton, merges ClearKarat's files on top, installs, migrates and seeds.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
cd "$HERE"

if [ ! -f artisan ]; then
  SKEL="$(mktemp -d)/skeleton"
  echo "==> Downloading Laravel 12 skeleton"
  composer create-project laravel/laravel "$SKEL" "^12.0" --no-install --no-scripts --no-interaction
  echo "==> Merging (ClearKarat files win)"
  cp -Rn "$SKEL"/. "$HERE"/
  rm -rf "$SKEL"
fi

echo "==> Installing PHP packages"
composer install --no-interaction
composer require laravel/sanctum:^4.0 --no-interaction

[ -f .env ] || cp .env.example .env
grep -q '^APP_KEY=base64' .env || php artisan key:generate
[ -f database/database.sqlite ] || touch database/database.sqlite

echo "==> Creating tables and demo data"
php artisan migrate:fresh --seed --force

echo "==> Running tests"
php tests/standalone/run.php
php artisan test

echo
echo "Done. Start the API with:  php artisan serve --host=0.0.0.0 --port=8000"
echo "Jeweller login: 9000000001 / password   Karigar login: 9000000002 / password"
