# Setup and Hostinger deployment

- [Run it on your computer](#run-it-on-your-computer)
- [Deploy to Hostinger Premium](#deploy-to-hostinger-premium)
- [Update a live site](#update-a-live-site)
- [Build the mobile app](#build-the-mobile-app)

## Run it on your computer

You need PHP 8.3 or newer with `pdo_mysql`, Composer, Node.js, and MySQL or MariaDB (XAMPP works).

1. Start MySQL and create an empty database named `agoowatch`.
2. In PowerShell:

   ```powershell
   cd backend
   composer install
   npm ci
   npm run build
   copy .env.example .env      # replaces the unused file from Laravel's installer
   php artisan key:generate
   ```

3. In `.env`, set `DB_USERNAME`, `DB_PASSWORD`, `ADMIN_EMAIL` and `ADMIN_PASSWORD` (10 characters or more).
4. Create the tables and the administrator, then start the site:

   ```powershell
   php artisan migrate --seed
   php artisan serve
   ```

5. Open http://localhost:8000.

Optional demo data, always labelled as demo:

```powershell
php artisan db:seed --class=DemoSeeder
php artisan agoowatch:demo-reading DEMO-B 80
```

Run the tests with `php artisan test`.

## Deploy to Hostinger Premium

Menu names in hPanel can change. Check that your plan currently offers PHP 8.3 or newer, SSH access and cron jobs. The site needs no Docker, Redis, WebSockets or background workers.

### 1. Prepare the hosting

1. In hPanel, select PHP 8.3 or newer for the website.
2. Under Databases, create a MySQL database and user. Note the full names, including the prefix.
3. Turn on the free SSL certificate and force HTTPS.
4. Turn on SSH access.

### 2. Build on your computer

```powershell
cd backend
npm ci
npm run build
```

Upload everything in `backend` **except** `.env`, `node_modules`, `vendor`, `tests` and `public/hot`. Include `public/build`, which Git ignores. Put it **beside** `public_html`, not inside it:

```text
domains/YOUR-DOMAIN/
  agoowatch/      the uploaded files
  public_html/    the only public folder
```

### 3. Install over SSH

```bash
cd ~/domains/YOUR-DOMAIN/agoowatch
php -v                       # must be 8.3 or newer
composer install --no-dev --optimize-autoloader
cp .env.example .env
nano .env
```

Hostinger may name Composer 2 `composer2`.

### 4. Configure `.env`

```ini
APP_ENV=production
APP_DEBUG=false
APP_URL=https://YOUR-DOMAIN
LOG_LEVEL=warning
DB_CONNECTION=mysql
DB_HOST=localhost
DB_DATABASE=full_database_name
DB_USERNAME=full_user_name
DB_PASSWORD="the database password"
SESSION_SECURE_COOKIE=true
ADMIN_EMAIL=your-email
ADMIN_PASSWORD="a long unique password"
```

Never upload `.env` to Git or place it in `public_html`.

### 5. Create the tables and set permissions

```bash
php artisan key:generate --force
php artisan migrate --seed --force
chmod 600 .env
chmod -R u+rwX storage bootstrap/cache
php artisan optimize
```

Then clear `ADMIN_PASSWORD` in `.env` and run `php artisan optimize` again. Never use 777 permissions.

Do not run `DemoSeeder` on the live site. It refuses to run in production.

### 6. Point the domain at `public`

`public_html` must serve only Laravel's `public` folder. First look inside `public_html` and back up anything you need.

```bash
cd ~/domains/YOUR-DOMAIN
mv public_html public_html_old
ln -s agoowatch/public public_html
```

If your plan does not allow a symbolic link, keep `public_html`, copy the contents of `agoowatch/public` into it, and change the three `__DIR__.'/../` paths in `public_html/index.php` to `__DIR__.'/../agoowatch/`. In that case, also add this line before `$app->handleRequest(...)` in that file: `$app->usePublicPath(__DIR__);`. Copy `public` again after every update.

### 7. Add the cron job

It copies readings from Firebase, if you use that, and records road status changes when readings go out of date. Run it every minute, or as often as your plan allows:

```text
/usr/bin/php /home/YOUR-USER/domains/YOUR-DOMAIN/agoowatch/artisan schedule:run
```

### 8. Check the live site

- `https://YOUR-DOMAIN/up` loads.
- `http://` redirects to `https://`.
- `https://YOUR-DOMAIN/.env` shows 404 or 403.
- You can sign in, and the map loads.
- `https://YOUR-DOMAIN/api/v1/dashboard` returns JSON.
- Database backups are on in hPanel, and you know how to restore one.

If you see error 500, read `storage/logs/laravel.log`. Do not turn on `APP_DEBUG`.

The maps use OpenStreetMap's public tile server, which is meant for light use. Choose a tile provider before a large public launch.

**Follow streets** in the road editor sends the points you mark to the OSRM demo server, which can be slow or unavailable. Set `AGOOWATCH_ROUTING_URL` to use another OSRM server, or leave it empty to turn the feature off. Visitors never use this service.

### Where the live site is

`https://agoowatch.ebnleadgen.online` is a subdomain, so its web folder is inside the main site's `public_html`. Only a link is kept there:

```text
~/agoowatch-app/                                                the application and its .env
~/domains/ebnleadgen.online/public_html/agoowatch  ->  ~/agoowatch-app/public
```

This server blocks `proc_open`, so `php artisan about` fails there, and Composer may too. Upload `vendor`, built on your computer with `composer install --no-dev --optimize-autoloader`, instead of running Composer on the server. The scheduled tasks do not need `proc_open`.

## Update a live site

Back up the database, upload the changed files including `public/build`, then:

```bash
php artisan down
composer install --no-dev --optimize-autoloader
php artisan migrate --force
php artisan optimize
php artisan up
```

## Build the mobile app

On the Android emulator, with the Laravel site running on the same computer:

```powershell
cd mobile
flutter run
```

Release builds need your HTTPS address:

```powershell
flutter build appbundle --dart-define=API_BASE_URL=https://YOUR-DOMAIN/api/v1
```

Before publishing, set your own Android signing key. Keep a safe copy: phones refuse updates signed with a different key.

### Offer the app on the website

The landing page shows a download button only when there is something to download. Choose one:

- **From your own site:** build an installable file, then upload it as `public/downloads/agoowatch.apk`. Upload it again after each new version.

  ```powershell
  flutter build apk --release --dart-define=API_BASE_URL=https://YOUR-DOMAIN/api/v1
  copy build\app\outputs\flutter-apk\app-release.apk ..\backend\public\downloads\agoowatch.apk
  ```

- **From Google Play:** set `AGOOWATCH_APP_STORE_URL` in `.env` to the store link, then run `php artisan optimize`. The link replaces the file.

Never upload the preview file from your own computer. It connects only to the Android emulator's host. Git ignores `public/downloads` for this reason.

Building for iOS needs a Mac with Xcode and an Apple developer account:

```bash
flutter build ipa --dart-define=API_BASE_URL=https://YOUR-DOMAIN/api/v1
```
