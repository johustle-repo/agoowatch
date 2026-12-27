# AgooWatch REST API

Base URL: `https://YOUR-DOMAIN/api/v1`

- Send `Accept: application/json`. Send JSON bodies with `Content-Type: application/json`.
- Successful responses put the result in `data`. Public endpoints add `meta.server_time`.
- Times in responses are UTC, for example `2026-01-31T04:00:00Z`.
- Coordinates in `geometry` are `[latitude, longitude]`.
- `is_demo: true` marks simulated data. Clients must label it and never show it as live.

The values below are examples of the format, not real measurements.

## Errors

| Status | Meaning |
| --- | --- |
| 401 | Missing or invalid token, or invalid device key |
| 403 | The account's role does not allow this, or the account or sensor is deactivated |
| 404 | Not found |
| 422 | Invalid input |
| 429 | Too many requests. Wait for the seconds in the `Retry-After` header |
| 500 | Server problem |

```json
{
  "message": "The water level cm field must be a number.",
  "errors": { "water_level_cm": ["The water level cm field must be a number."] }
}
```

`errors` is present only with status 422.

## Status values

| Field | Values |
| --- | --- |
| Sensor status | `normal`, `alert`, `critical`, `unclassified` (no threshold set), `unknown` (no current reading) |
| Road status | `clear`, `potentially_unsafe`, `impassable`, `unknown` |
| Alternatives state | `available`, `none_verified`, `not_needed`, `unknown` |

`unknown` and `unclassified` do not mean safe.

## Public endpoints

No login. Limit: 120 requests per minute. Poll no more than once every 30 seconds.

### GET /dashboard

Everything the main screens need in one request.

```json
{
  "data": {
    "summary": {
      "live": { "sensors": 0, "normal": 0, "alert": 0, "critical": 0, "unclassified": 0, "unknown": 0, "affected_roads": 0, "active_alerts": 0 },
      "demo": { "sensors": 3, "normal": 1, "alert": 1, "critical": 1, "unclassified": 0, "unknown": 0, "affected_roads": 2, "active_alerts": 2 }
    },
    "sensors": [],
    "roads": [],
    "active_alerts": []
  },
  "meta": { "server_time": "2026-01-31T04:00:00Z" }
}
```

### GET /sensors

```json
{
  "id": 1,
  "code": "DEMO-A",
  "name": "Demo sensor A",
  "description": "Fictional sensor for demonstration only.",
  "latitude": 16.324,
  "longitude": 120.364,
  "is_demo": true,
  "status": "critical",
  "status_label": "Critical",
  "uses_flood_switches": false,
  "is_stale": false,
  "threshold": { "alert_level_cm": 50, "critical_level_cm": 100 },
  "latest_reading": {
    "id": 5,
    "water_level_cm": 130,
    "device_state": null,
    "switches_wet": null,
    "level_label": "130 cm",
    "temperature_c": null,
    "humidity_percent": null,
    "rain": null,
    "wind_direction": null,
    "wind_speed": null,
    "status": "critical",
    "status_label": "Critical",
    "recorded_at": "2026-01-31T04:00:00Z",
    "is_demo": true
  }
}
```

Sensors imported from Firebase report a flood state from switches. For them `water_level_cm` and `threshold` are `null` and `device_state` holds the device's own text. `switches_wet` is how many of its four switches are wet, or `null` for a sensor fault. Always display `level_label`, which works for both kinds.

`threshold` and `latest_reading` can be null.

### GET /sensors/{id}/readings

Newest first. Optional query: `page`, `per_page` (1 to 100, default 25). `meta` also has `current_page`, `last_page` and `total`. A reading's `status` is the one it had when received.

### GET /roads

```json
{
  "id": 1,
  "name": "Demo road 1",
  "description": "Simulated condition for demonstration only.",
  "geometry": [[16.320247, 120.367658], [16.315153, 120.368623]],
  "sensor_id": 1,
  "is_demo": true,
  "status": "potentially_unsafe",
  "status_label": "Potentially unsafe",
  "reason": "Sensor DEMO-A is at Critical level.",
  "evidence_at": "2026-01-31T04:00:00Z"
}
```

### GET /roads/{id}

The road, plus:

```json
"alternatives": {
  "state": "available",
  "message": "These routes have been verified and show no hazard in current data. Conditions can change, so follow local authorities.",
  "routes": [
    {
      "id": 1,
      "name": "Demo detour via roads 2 and 3",
      "roads": ["Demo road 2", "Demo road 3"],
      "geometry": [[16.320247, 120.367658], [16.318002, 120.373727], [16.315153, 120.368623]],
      "distance_m": 1546,
      "verified_at": "2026-01-31T03:00:00Z",
      "is_demo": true
    }
  ]
}
```

The `geometry` above is shortened. It is one continuous line that starts and ends on the affected road.

Always show `message`. `routes` is empty unless `state` is `available`. Do not reuse saved routes when offline.

### GET /alerts

Newest first, including history. Optional query: `status` (`active` or `resolved`), `page`, `per_page`.

```json
{
  "id": 1,
  "level": "critical",
  "level_label": "Critical",
  "source": "sensor",
  "title": "Critical water level at Demo sensor A",
  "message": "DEMO DATA. Sensor DEMO-A recorded 130 cm, which reaches its Critical threshold.",
  "sensor_id": 1,
  "is_demo": true,
  "is_active": true,
  "started_at": "2026-01-31T04:00:00Z",
  "resolved_at": null
}
```

`source` is `sensor` (automatic) or `manual` (published by an administrator).

## Accounts

### POST /auth/login

Limit: 5 attempts per minute for each email and address.

```json
{ "email": "person@example.com", "password": "...", "device_name": "Android phone" }
```

Response 200:

```json
{ "data": { "token": "1|...", "user": { "id": 1, "name": "Name", "email": "person@example.com", "role": "staff" } } }
```

Send the token as `Authorization: Bearer TOKEN`. It lasts 30 days, and ends early when the account's role, password or active state changes.

### GET /auth/me

Returns the user.

### POST /auth/logout

Ends this token. Response 204 without a body.

## Staff endpoints

These need the `staff` or `admin` role.

### GET /roads/{id}/reports

The newest 50 reports.

### POST /roads/{id}/reports

```json
{ "condition": "caution", "note": "Optional, up to 500 characters" }
```

`condition` is `passable`, `caution` or `impassable`. Response 201:

```json
{ "data": { "id": 1, "condition": "caution", "note": "...", "reported_by": "Name", "created_at": "2026-01-31T04:00:00Z" } }
```

### GET /my/reports

The newest 20 reports sent by the signed-in person. Each has the fields above plus `"road": { "id": 1, "name": "...", "is_demo": false }`.

## Administrator endpoints

These need the `admin` role.

### GET /admin/overview

`summary` (as in `/dashboard`), `roads` (`live` and `demo` counts), `users` (active accounts), `recent_reports` (newest 10, from everyone) and `tasks`:

```json
{ "key": "routes_unverified", "count": 2, "title": "Detours waiting for verification", "detail": "..." }
```

`key` is `sensors_without_status`, `sensors_inactive` or `routes_unverified`. Tasks with nothing to do are left out.

### POST /alerts

Publishes an alert to everyone immediately.

```json
{ "level": "alert", "title": "Up to 160 characters", "message": "Up to 1000 characters" }
```

`level` is `alert` or `critical`. Response 201: the alert.

### POST /alerts/{id}/resolve

Ends an alert that an administrator published. Returns the alert. Alerts raised by a sensor return 422, because they end only when the water level returns to Normal.

## Sensor devices

### POST /device/readings

Uses the header `X-Device-Key`. See [sensor-devices.md](sensor-devices.md).
