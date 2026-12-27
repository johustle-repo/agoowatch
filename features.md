# AgooWatch: features, architecture and plan

AgooWatch is a flood-monitoring and road-rerouting system for Agoo, La Union, Philippines.

1. [Requirements](#1-requirements)
2. [Analysis and decisions](#2-analysis-and-decisions)
3. [Architecture](#3-architecture)
4. [Folder structure](#4-folder-structure)
5. [MySQL data model](#5-mysql-data-model)
6. [API endpoint plan](#6-api-endpoint-plan)
7. [Project phases](#7-project-phases)

## 1. Requirements

### Technology stack

| Part | Required technology |
| --- | --- |
| Web frontend and backend | Laravel with PHP |
| Web UI | Laravel Blade and Tailwind CSS |
| Mobile app | Flutter with Dart (Android and iOS) |
| Database | MySQL |
| Hosting target | Hostinger Premium web hosting |

### Architecture rules

- Laravel is both the backend and the web app.
- Laravel provides a REST API for the Flutter app and the IoT sensors.
- Web and mobile share one Laravel backend and one MySQL database.
- No Docker, Redis, inbound WebSockets or always-running background workers.
- Updates use normal HTTP requests and polling.

### User roles

| Role | Can do |
| --- | --- |
| Public user | View flood conditions, sensor locations, affected roads, alerts and available alternative routes |
| Responder / staff | Everything above, plus view operational information and report road conditions |
| Administrator | Everything above, plus manage sensors, road segments, thresholds, alerts and user accounts |

### Core features

1. Sensor readings with location, timestamp, water level and flood status.
2. Configurable Normal / Alert / Critical thresholds, editable by administrators.
3. Sensors and affected road segments on a map.
4. A road is marked potentially unsafe when its sensor reaches the configured threshold.
5. An alternative route is recommended only when road-network and hazard data support it. Otherwise the app says that no verified alternative is available.
6. Dashboard summaries and alert history.
7. Login and role-based access.
8. Validation and security for data from the web, mobile and devices.

### Web app

- Responsive for desktop and mobile browsers.
- Dashboard, live map, alerts and administration pages.
- Clear status colours, readable labels and accessible controls.

### Mobile app

- Login, dashboard, map, flood alerts and road conditions.
- Uses the documented Laravel REST API.
- Handles slow or missing connections and shows the last update time.

### Backend and database

- Migrations and seeders for the schema.
- Stores users, sensors, readings, road segments, thresholds, alerts and route status.
- Timestamps and validation on incoming readings.
- Laravel authentication and role-based authorization.
- Secrets only in environment variables, never in source control.
- Documented endpoints, request and response formats, and errors.

### Data honesty

- Simulated readings are always labelled as demo data and never shown as live.
- No invented sensor locations, measurements, road closures or official alerts.

### Documentation

- Setup and Hostinger deployment: environment, database, migrations, storage permissions, HTTPS.
- How real sensors later send readings to the API.

## 2. Analysis and decisions

| Question | Decision |
| --- | --- |
| What happens to the existing Firebase app? | It stays unchanged in the repository root. The new system lives in `backend/` and `mobile/`. No Firebase data is migrated. |
| Do public users need an account? | No. Safety information is readable without login. Accounts are for staff and administrators, and administrators create them. |
| What if no threshold is set? | The status is **Not classified**. The system never guesses "Normal". |
| What if a sensor goes quiet? | A reading older than `AGOOWATCH_STALE_MINUTES` (60) is out of date. An old Normal reading counts as **Unknown**. An old Alert or Critical reading keeps the road marked unsafe until newer data clears it. |
| What if a staff report and a sensor disagree? | The more cautious one wins. A staff "passable" report cannot override a sensor at its threshold. |
| When is an alternative recommended? | Only when all of these hold: its road segments join end to end, an administrator has verified it, and every segment currently has evidence of being passable (a fresh Normal reading or a recent staff report). Unknown is not enough. |
| How do devices authenticate? | Each sensor has its own random key, shown once and stored only as a SHA-256 hash. It can be replaced at any time. |
| How is demo data kept apart? | `is_demo` belongs to the sensor or road and is copied to its readings and alerts by the server. A device cannot set it. Demo seeding is refused in production. |
| How does it run without workers? | Readings are processed inside the HTTP request. One optional cron job refreshes stale statuses, and status is also worked out on every read. |

## 3. Architecture

```text
 IoT sensors ── HTTPS POST + device key ──┐
                                          v
 Flutter app ── HTTPS JSON (polling) ─> Laravel ──> MySQL
                                          ^
 Browser ───── HTTPS Blade + polling ─────┘
```

A new reading follows this path:

1. Check the device key and rate limit.
2. Validate the level and timestamp.
3. Classify it with the sensor's threshold, or the default one.
4. Store it. A repeated timestamp is treated as a safe retry.
5. If it is the newest reading, open, change or resolve the sensor's alert.
6. Re-evaluate linked roads and log any status change.

## 4. Folder structure

```text
features.md               this document
backend/                  Laravel app, web UI and API
  app/Enums               roles and statuses
  app/Http/Controllers    Api/, Admin/ and web pages
  app/Models
  app/Services            flood classification, road status, alternatives
  database/migrations, database/seeders
  resources/views         Blade pages
  routes/web.php, routes/api.php
  tests/Feature
mobile/                   Flutter app
  lib/data                API client, cache, models
  lib/screens             dashboard, map, alerts, roads, login
docs/agoowatch/           API, deployment and sensor guides
lib/, functions/, ...     existing Firebase app (unchanged)
```

## 5. MySQL data model

| Table | Main columns |
| --- | --- |
| `users` | name, email, password, role (`public`, `staff`, `admin`), is_active |
| `sensors` | code, name, latitude, longitude, is_active, is_demo, device_key_hash, last_seen_at |
| `thresholds` | sensor_id (null = default), alert_level_cm, critical_level_cm |
| `sensor_readings` | sensor_id, water_level_cm, status, recorded_at, is_demo; unique on sensor and time |
| `road_segments` | name, geometry (JSON points), sensor_id, unsafe_at, status, is_demo |
| `road_reports` | road_segment_id, user_id, condition, note |
| `road_status_logs` | road_segment_id, status, reason, created_at |
| `alternative_routes` | road_segment_id (the affected road), name, verified_by, verified_at |
| `alternative_route_segments` | alternative_route_id, road_segment_id, position |
| `alerts` | sensor_id, level, title, message, source, is_demo, started_at, resolved_at, created_by |

Times are stored in UTC and shown in Philippine time.

## 6. API endpoint plan

Base path `/api/v1`. Full formats are in [docs/agoowatch/api.md](docs/agoowatch/api.md).

| Method | Path | Access |
| --- | --- | --- |
| GET | `/dashboard` | Public |
| GET | `/sensors`, `/sensors/{id}/readings` | Public |
| GET | `/roads`, `/roads/{id}` (includes alternatives) | Public |
| GET | `/alerts` | Public |
| POST | `/auth/login` | Public, rate limited |
| GET / POST | `/auth/me`, `/auth/logout` | Signed in |
| GET / POST | `/roads/{id}/reports` | Staff, admin |
| POST | `/device/readings` | Device key |

Administration is done in the web app.

## 7. Project phases

Status on December 27, 2026.

| Phase | What it covers | Status |
| --- | --- | --- |
| 1. Planning | Requirements, architecture, data model, API plan | Done |
| 2. Backend and database | Tables, flood classification, road status, alerts, demo data | Done |
| 3. REST API | Public, staff and sensor endpoints, with documentation | Done |
| 4. Web app | Dashboard, map, alerts, sign-in, administration | Done. Tested in a real browser for every role |
| 5. Mobile app | Flutter app with saved data for poor connections | Done for Android. The iOS build needs a Mac |
| 6. Maps, logo and layout | Detours that follow streets, new logo and design | Done |
| 7. Real local data | Sensor locations, thresholds from local authorities, roads, detours checked in person | To do |
| 8. Sensor hardware | Build, install and calibrate devices, and connect them to the API | To do. Guide written |
| 9. Field testing | Trial with staff and residents, fix what they find | To do |
| 10. Launch | Hostinger deployment, domain and HTTPS, backups, app store release | Website online for testing since December 27, 2026. Cron job, backups and app release to do |
| 11. Operation | Monitoring, sensor maintenance, threshold reviews | After launch |

Phases 7 and 8 can run at the same time. Do not announce the site to the public before phase 9 is complete.
