#!/bin/bash
set -e
API=/var/www/wiarch/wi-cart/apps/api

# Ensure Laravel storage dirs exist (view compiler needs them)
mkdir -p "$API/storage/framework/"{cache,sessions,views,testing} \
         "$API/storage/logs" \
         "$API/bootstrap/cache"
chown -R www-data:www-data "$API/storage" "$API/bootstrap/cache"
chmod -R ug+rwx "$API/storage" "$API/bootstrap/cache"

cd "$API"
php artisan route:clear
php artisan config:cache
php artisan route:cache

# Deploy apache conf if present
if [[ -f /var/www/wiarch/wi-cart/scripts/vps/wi-cart.apache.conf ]]; then
  cp /var/www/wiarch/wi-cart/scripts/vps/wi-cart.apache.conf /etc/apache2/sites-available/wi-cart.conf
  apache2ctl configtest
  systemctl reload apache2
fi

echo '--- routes ---'
php artisan route:list --path=auth
echo '--- probe ---'
curl -s -o /tmp/gauth.out -w 'HTTP %{http_code}\n' -X POST 'http://127.0.0.1/api/auth/google' \
  -H 'Host: wi-cart.wiarch.net' \
  -H 'Accept: application/json' \
  -H 'Content-Type: application/json' \
  -d '{"id_token":"bad","device_name":"test"}'
cat /tmp/gauth.out; echo
