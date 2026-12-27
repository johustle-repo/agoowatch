<p align="center"><img src="images/logo-agoo.png" alt="AgooWatch logo" width="130"></p>

# AgooWatch

Flood monitoring and road rerouting for Agoo, La Union, Philippines. AgooWatch shows water levels from sensors, marks roads that may be flooded, and suggests a detour only when someone has checked it.

**Website:** https://agoowatch.ebnleadgen.online

> [!WARNING]
> AgooWatch is still being tested and is not an official warning service. It has no sensor installed in Agoo yet. Follow local authorities, and call 911 in an emergency.

![The AgooWatch website](docs/images/website.webp)

## What it does

- **Water levels:** shows each sensor's place, reading, time and status: Normal, Alert, Critical or Unknown.
- **Road status:** marks a road as potentially unsafe when its sensor reaches a set limit or a responder reports a problem.
- **Detours:** shows an alternative route only if an administrator verified it and current data shows no hazard on its roads. Otherwise it says that none is available.
- **Alerts:** raises them from sensor readings, and lets administrators publish their own.
- **Mobile app:** keeps the last update on the phone, with its time, when the connection drops.

Three rules protect people who rely on it:

1. Old or missing data is never shown as safe.
2. When sources disagree, the most cautious one wins.
3. Simulated data is always labelled **DEMO DATA** and is blocked on the live site.

![The mobile app: welcome page, map and responder tasks, with demo data](docs/images/mobile-app.webp)

## Who uses it

| Role | Opens on | Can do |
| --- | --- | --- |
| Public | Dashboard | View conditions, map, alerts, roads and detours. No account needed |
| Responder / staff | My tasks | Everything above, and report road conditions |
| Administrator | Overview | Everything above, and manage sensors, limits, roads, detours, alerts and users |

Administrators create the accounts. There is no public sign-up.

## How it works

```mermaid
flowchart LR
    S[Sensor device] -->|HTTPS| L[Laravel website and API]
    F[(Firebase)] -->|copied every minute| L
    D[Current test device] --> F
    L <--> M[(MySQL)]
    L --> W[Web browser]
    L <--> A[Mobile app]
```

| Part | Built with |
| --- | --- |
| Website and API | Laravel 13, PHP 8.3 or newer, Blade, Tailwind CSS 4, Leaflet |
| Mobile app | Flutter, Dart 3.11 or newer |
| Database | MySQL or MariaDB |
| Hosting | Hostinger shared hosting. No Docker, Redis or background workers |

## Project folders

| Folder | Contents |
| --- | --- |
| [`backend/`](backend) | Website, administration pages and REST API |
| [`mobile/`](mobile) | Mobile app |
| [`docs/agoowatch/`](docs/agoowatch) | Guides for setup, the API and sensors |
| `lib/`, `android/`, `web/`, `functions/` | The earlier Firebase app, kept for reference. See [below](#earlier-firebase-app) |

## Run it on your computer

You need PHP 8.3 or newer with `pdo_mysql`, Composer, Node.js, and MySQL or MariaDB (XAMPP works). The mobile app also needs Flutter.

**1. Prepare the website.** Create an empty database named `agoowatch`, then in PowerShell:

```powershell
cd backend
composer install
npm ci
npm run build
copy .env.example .env
php artisan key:generate
```

**2. Edit `backend/.env`.** Set `DB_USERNAME`, `DB_PASSWORD`, `ADMIN_EMAIL` and `ADMIN_PASSWORD` (10 characters or more).

**3. Create the tables and start the site.** The second line adds labelled demo data and is optional.

```powershell
php artisan migrate --seed
php artisan db:seed --class=DemoSeeder
php artisan serve
```

Open http://localhost:8000 and sign in with the administrator you set.

**4. Start the mobile app.** Keep the site running, open an Android emulator, then use a second PowerShell window:

```powershell
cd mobile
flutter pub get
flutter run
```

The emulator finds the site by itself. For a real phone, build the app with your site's `https` address, as the [setup guide](docs/agoowatch/deployment-hostinger.md#build-the-mobile-app) explains.

## Run the tests

```powershell
cd backend
php artisan test

cd ..\mobile
flutter analyze
flutter test
```

## Guides

| Guide | Use it to |
| --- | --- |
| [Setup and deployment](docs/agoowatch/deployment-hostinger.md) | Install, put online, update, and build the mobile app |
| [REST API](docs/agoowatch/api.md) | Connect an app or another system |
| [Connecting sensors](docs/agoowatch/sensor-devices.md) | Send readings directly or through Firebase |
| [Features and plan](features.md) | Read the requirements, design decisions and database model |

## Status

As of December 27, 2026:

| Area | Status |
| --- | --- |
| Website and API | Working and online for testing |
| Android app | Working in the emulator. A version for real phones is not built yet |
| iPhone app | Not built. It needs a Mac |
| Sensor | One test device, not installed in Agoo. Its last reading is from September 19, 2026 |
| Flood limits, roads and detours | Waiting for confirmed local data |
| Field testing | Not started |

All phases are listed in [features.md](features.md#7-project-phases).

## Keep it secure

- Never commit `.env` files, `accounts.md`, device keys, Wi-Fi passwords or Firebase secrets.
- Remove passwords from device code before adding it to Git.
- Get flood limits from local authorities, and have someone check each detour in person before verifying it.
- Give every responder their own account, so each report shows who sent it.

## Earlier Firebase app

The project began as **FloodNav**, a Flutter app built directly on Firebase. Its code is still in the main folder and has separate accounts and data. New work belongs in `backend/` and `mobile/`. Its current Firebase settings are not in this repository, so it does not run from a fresh copy.

## Credits

Map data © [OpenStreetMap](https://www.openstreetmap.org/copyright) contributors.
