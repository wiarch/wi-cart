#!/bin/bash
set -e
cd /var/www/wiarch/wi-cart/apps/api
grep -E 'GOOGLE|APP_URL' .env | sed 's/SECRET=.*/SECRET=***/'
echo '--- config ---'
php artisan tinker --execute='print_r(config("services.google"));'
echo '--- log ---'
tail -n 60 storage/logs/laravel.log 2>/dev/null || true
echo '--- route ---'
php artisan route:list --path=auth/google 2>/dev/null || true
