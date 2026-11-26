# Genulead AI

A research prototype for recording walking-session sensor signals and patient-reported knee symptoms. This repository publishes the current source snapshot and a Flutter mobile design preview.

## Source reviewed

The source repository URL supplied for this milestone is [oa-screening-system](https://github.com/luffy-008-sudo/oa-screening-system). The local workspace HEAD reviewed is `e51c1cc78618eb341e0ba3359678dc433759c887`; later uncommitted local changes are also represented in the project snapshot.

## Current status

| Area | Status |
|---|---|
| Existing source implementation | Python serial-to-Firebase bridge, Streamlit/Python analytics, session and feature extraction, AI report generator, Firebase rules, tests. |
| Verified on physical hardware | No physical hardware verification evidence was found. |
| Designed in the mobile UI milestone | Flutter UI preview, eight-screen flow, original three-channel stride ribbon. |
| Awaiting verification | Real mobile capture and persistence, device tests, AI analysis for mobile sessions, clinician PDF export/share, physical sensor calibration and acceptance. |

## Hardware and data path in reviewed source

The reviewed README describes an ESP32 with three FSRs at GPIO 34/35/32 (heel, midfoot, forefoot) and one MPU6050 on I²C GPIO 21/22. The documented data path is USB serial to a Python bridge, then Firebase Realtime Database/Firestore and Python analytics/dashboard. This documents repository behavior; it does not establish that the wearable was physically tested.

Later local workspace firmware uses heel/ball/toe names and two MPU6050s through a TCA9548A mux; that later change is unverified.

## Mobile preview

From `mobile/`:

```powershell
flutter pub get
flutter run -d chrome --dart-define=KINETIX_PREVIEW=true
```

The preview uses demo interactions only. It does not demonstrate live mobile capture, AI analysis, or report sharing.

This is an awareness and research prototype, not a medical diagnosis.
