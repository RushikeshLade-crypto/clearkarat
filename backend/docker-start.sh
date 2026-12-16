#!/bin/sh
# Container start: listen on the host's $PORT, apply migrations, optionally load demo data, start Apache.
set -e
PORT="${PORT:-80}"
sed -i "s/^Listen .*/Listen ${PORT}/" /etc/apache2/ports.conf
sed -i "s/<VirtualHost \*:[0-9]*>/<VirtualHost *:${PORT}>/" /etc/apache2/sites-available/000-default.conf

php artisan config:cache
php artisan route:cache
php artisan migrate --force

# Set SEED_DEMO=true to load the demo jeweller and karigars (safe to repeat: it skips if already loaded).
if [ "$SEED_DEMO" = "true" ]; then
  php artisan db:seed --force
fi

exec apache2-foreground
