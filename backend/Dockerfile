# ClearKarat API container (used for Render, Railway, Fly.io or any Docker host).
# Builds from this folder alone: it fetches the Laravel 12 skeleton and lays ClearKarat's files on top.
FROM php:8.3-apache

RUN apt-get update && apt-get install -y --no-install-recommends git unzip libpq-dev libzip-dev \
 && docker-php-ext-install pdo_pgsql zip bcmath \
 && a2enmod rewrite \
 && rm -rf /var/lib/apt/lists/*

COPY --from=composer:2 /usr/bin/composer /usr/bin/composer

# Serve Laravel's public/ folder and allow its .htaccess rewrites
ENV APACHE_DOCUMENT_ROOT=/var/www/html/public
RUN sed -ri -e 's!/var/www/html!${APACHE_DOCUMENT_ROOT}!g' /etc/apache2/sites-available/*.conf \
 && sed -ri -e 's!/var/www/!${APACHE_DOCUMENT_ROOT}!g' /etc/apache2/apache2.conf /etc/apache2/conf-available/*.conf \
 && sed -i 's/AllowOverride None/AllowOverride All/g' /etc/apache2/apache2.conf

WORKDIR /var/www/html

RUN composer create-project laravel/laravel /tmp/skel "^12.0" --no-install --no-scripts --no-interaction \
 && cp -a /tmp/skel/. /var/www/html/ && rm -rf /tmp/skel

COPY . /var/www/html/

RUN composer require laravel/sanctum:^4.0 --no-update --no-interaction \
 && composer update --no-dev --optimize-autoloader --no-interaction \
 && chown -R www-data:www-data storage bootstrap/cache

COPY docker-start.sh /usr/local/bin/docker-start.sh
RUN sed -i 's/\r$//' /usr/local/bin/docker-start.sh && chmod +x /usr/local/bin/docker-start.sh

CMD ["/usr/local/bin/docker-start.sh"]
