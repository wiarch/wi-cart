#!/bin/bash
cd /var/www/wiarch/wi-cart/apps/api
echo '--- storage ---'
ls -la storage/framework
ls -la bootstrap/cache
echo '--- post bad token ---'
curl -s -o /tmp/gauth.out -w 'HTTP %{http_code}\n' -X POST 'http://127.0.0.1/api/auth/google' \
  -H 'Host: wi-cart.wiarch.net' \
  -H 'Accept: application/json' \
  -H 'Content-Type: application/json' \
  -d '{"id_token":"bad","device_name":"test"}'
head -c 800 /tmp/gauth.out; echo
echo '--- recent log ---'
tail -n 30 storage/logs/laravel.log | grep -E 'ERROR|id_token|Google|auth' || tail -n 15 storage/logs/laravel.log
