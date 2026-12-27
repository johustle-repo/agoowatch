# Connecting real sensors

Any device that can make an HTTPS request can send readings, such as an ESP32 with Wi-Fi or a mobile data modem.

## 1. Register the sensor

1. Sign in as an administrator and open **Administration > Sensors and thresholds > Add sensor**.
2. Enter its real surveyed location.
3. Enter its thresholds. Get these from local flood authorities, because they depend on where the sensor is installed.
4. Copy the device key. It is shown once.

Demo sensors cannot become real ones. Always register real hardware as a new sensor.

## 2. Send readings

```http
POST /api/v1/device/readings
X-Device-Key: agw_your_key
Content-Type: application/json
Accept: application/json

{ "water_level_cm": 42.5, "recorded_at": "2026-01-31T12:00:00+08:00" }
```

| Field | Rule |
| --- | --- |
| `water_level_cm` | Number from 0 to `AGOOWATCH_MAX_WATER_LEVEL_CM` (2000). Water height, not the distance from the sensor to the water |
| `recorded_at` | Date and time with a time zone: `Z` or an offset such as `+08:00`. Within the last 7 days and not in the future |

An ultrasonic sensor measures distance, so convert first: `water level = mounting height - measured distance`.

| Response | What the device should do |
| --- | --- |
| 201 | Saved |
| 200 | Already saved. This is a safe repeat |
| 401 or 403 | Stop and check the key and whether the sensor is active |
| 422 | Do not resend. Check the value and the clock |
| 429, 5xx or no connection | Wait, then resend with the **same** `recorded_at` |

The limit is 30 requests per minute. One reading every 1 to 5 minutes is enough. Send at least once within `AGOOWATCH_STALE_MINUTES` (60), or the status becomes Unknown.

## 3. Test with curl

```bash
curl -X POST https://YOUR-DOMAIN/api/v1/device/readings \
  -H "X-Device-Key: agw_your_key" \
  -H "Content-Type: application/json" -H "Accept: application/json" \
  -d "{\"water_level_cm\": 5, \"recorded_at\": \"$(date -u +%Y-%m-%dT%H:%M:%SZ)\"}"
```

A test on a real sensor becomes part of its public history. To try the format first, use a demo sensor: create a new key for it in Administration.

## 4. ESP32 example

This sketch has not been run on hardware. Adjust it for your board and sensor.

```cpp
#include <WiFi.h>
#include <WiFiClientSecure.h>
#include <HTTPClient.h>
#include <time.h>
#include "secrets.h"  // WIFI_SSID, WIFI_PASS, DEVICE_KEY, ROOT_CA. Keep out of source control.

const char* URL = "https://YOUR-DOMAIN/api/v1/device/readings";

float readWaterLevelCm();  // Your sensor code. Return a negative number if the reading failed.

void setup() {
  WiFi.begin(WIFI_SSID, WIFI_PASS);
  while (WiFi.status() != WL_CONNECTED) delay(500);
  configTime(0, 0, "pool.ntp.org");  // UTC
}

void loop() {
  time_t now = time(nullptr);
  float level = readWaterLevelCm();
  if (now > 1700000000 && level >= 0) {  // The clock is set and the reading is valid
    char at[25], body[96];
    strftime(at, sizeof at, "%Y-%m-%dT%H:%M:%SZ", gmtime(&now));
    snprintf(body, sizeof body, "{\"water_level_cm\":%.1f,\"recorded_at\":\"%s\"}", level, at);

    for (int attempt = 0; attempt < 4; attempt++) {
      WiFiClientSecure client;
      client.setCACert(ROOT_CA);  // Never use setInsecure()
      HTTPClient http;
      http.begin(client, URL);
      http.addHeader("Content-Type", "application/json");
      http.addHeader("Accept", "application/json");
      http.addHeader("X-Device-Key", DEVICE_KEY);
      int code = http.POST(body);
      http.end();
      if (code > 0 && code < 500 && code != 429) break;
      delay(5000 << attempt);
    }
  }
  delay(5UL * 60UL * 1000UL);
}
```

## 5. Import from the existing Firebase device

The current Arduino device (`floodnav-ino-codes/device2`) writes to Firebase at `devices/sensor-node-01/history`. Laravel can copy those readings into MySQL without any change to the device.

1. Set `FIREBASE_DATABASE_URL` in `.env`. Set `FIREBASE_DATABASE_SECRET` too once the Firebase rules block public reads.
2. In Administration, add or edit the sensor and enter `sensor-node-01` as its **Firebase device ID**.
3. Select **Fetch now** to test, then set up the cron job so it runs every minute. By hand: `php artisan agoowatch:firebase-import`. On your computer, `php artisan schedule:work` runs it every minute.

| Device text | Switches wet | AgooWatch status |
| --- | --- | --- |
| `NO FLOOD` | None | Normal |
| `NORMAL` | Lowest | Normal |
| `WARNING` | Lowest two | Alert |
| `CRITICAL` | Lowest three | Critical |
| `DANGER` | All four | Critical |
| `INVALID FLOOD SEQUENCE` or anything else | Impossible combination | Unknown, shown as "Sensor fault". It never clears an earlier hazard |

- The device sends no height, so none is stored. Record the real height of each switch when installing it.
- The device writes every 5 seconds. Every change of state is stored, and otherwise one reading per `FIREBASE_KEEP_SECONDS` (60). Set it to 0 to keep everything, about 17,000 rows a day.
- Time comes from the `timestamp` text (Philippine time). The device's `ts` number is 8 hours ahead because the firmware adds the UTC offset to it.
- A state that starts and ends between two runs is stored, but does not raise an alert.
- Each run reads up to 5,000 entries, so a long backlog takes several runs.
- Firebase is only read. Nothing there is changed or deleted, so its history keeps growing.

## Security

- Give each sensor its own key. Never share one or put it in the mobile app.
- If a device is lost or stolen, select **Create new key**. The old key stops working at once.
- Always use HTTPS and check the server certificate.
