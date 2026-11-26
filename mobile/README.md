# KINETIX OA Android app

## Review the layout locally (no account or key)

From the repository root, run:

```powershell
cd .\mobile
flutter run -d chrome --dart-define=KINETIX_PREVIEW=true
```

This opens the KneeTrace paper-and-ink design preview in Chrome. The `DESIGN DEMO` label and explicit sample-data copy distinguish fixtures from real readings. Navigation and preview controls work, but no data is saved or sent to Supabase. Close it with `q` in the terminal. A normal app run without `KINETIX_PREVIEW=true` still uses the configured backend.

For an Android phone with Flutter's Android SDK installed, use `flutter run -d <device-id> --dart-define=KINETIX_PREVIEW=true`. The standard iOS runner is present in `ios/`; build it from macOS with Xcode. The preview needs no Supabase key. The animation responds independently to heel, ball, and toe in setup; the live demo is explicitly simulated.

Verification: `flutter test` passed the phone-width journey and reduced-motion checks; `flutter build web --dart-define=KINETIX_PREVIEW=true` succeeded. Android packaging was attempted but this Windows machine has no Android SDK. No physical wearable was available for verification. The design preview does not yet persist sessions or generate/share a PDF, so use the existing authenticated backend run for real Supabase readings.

The eight-screen review board is [ui-board.html](ui-board.html). Open it locally in Chrome to compare the screen hierarchy at once. The Flutter preview is the interactive source; the board is a static design map.

The app reads `devices`, `sensor_readings`, and `sessions` from Supabase. A signed-in user sees only devices assigned to that user's Auth ID. The ESP32 sends readings directly over Wi-Fi. The laptop USB/Firebase bridge is retained as legacy source code, but is not part of this app's data path.

1. In AstroCare, apply `supabase/migrations/001_sensor_tables.sql` once. It is already applied to project `punrksbrtjbyxuvavrjj`.
2. Create or confirm an email user in Supabase Auth. Assign a device with SQL in the Supabase dashboard: `insert into public.devices(id, owner, name) values ('esp32-leg-01', '<AUTH_USER_UUID>', 'Monitored leg');`. Do not use a patient email as a device ID.
3. Copy `firmware/esp32_gait_acquisition/secrets.example.h` to `secrets.h`. Add the Wi-Fi credentials, project URL, legacy anon JWT, device ID, and the verified root CA for the current TLS chain. Never put the service role key on the board or phone. Flash the sketch with ESP32 board support and ArduinoJson v7.
4. With Flutter and an Android SDK installed, run `flutter pub get` then `flutter run --dart-define=SUPABASE_URL=https://<ref>.supabase.co --dart-define=SUPABASE_ANON_KEY=<anon-jwt>` from `mobile/`. Do not commit a command containing a real key to shell history or documentation.
5. Sign in. Select the assigned device. The live screen loads the latest 100 rows and subscribes to new inserts. History shows retained summaries and available raw charts.

The sample interval is 20 ms. Every fifth sample is queued for upload; roughly ten rows are sent per HTTPS batch. A successful response is HTTP 201. The UI's “Live” state requires a connected Realtime channel and a device timestamp within three seconds. The one-second end-to-end target requires measurement on the actual hotspot, Supabase project, and Android phone.

To run the seven-day raw-data cleanup, review and apply `supabase/retention.sql` after enabling `pg_cron`. Session summaries remain. The anon insert path is for a demonstration: a public anon key plus a known device ID cannot authenticate physical hardware. A per-device secret checked by an Edge Function is the appropriate hardening step.

## Hardware acceptance

- Press heel, ball, and toe separately; confirm the matching ADC bar responds while the other two stay near their rest values.
- Move each IMU separately; confirm thigh and shank motion channels respond. Check sensor axis alignment before interpreting knee angle.
- Record a real walk; check sample cadence, UTC timestamps, current session ID, step count, and missing rows.
- Disconnect the ESP32 hotspot and reconnect it; confirm queued timestamps remain ordered and no duplicate rows appear.
- Disable phone internet and restore it; confirm “Offline,” then catch-up without filling missing periods.
- Open history and a session; confirm only real samples appear. Online tips require the `session-tips` Edge Function and a server-side Gemini key; the app uses local rules otherwise.

This is an awareness prototype, not a medical diagnosis. Knee angle and step counting require physical calibration and validation before clinical interpretation.
