# Campus Mapper (`mobile/`)

Flutter Android app for Phase 1 indoor Wi-Fi AP fingerprinting (Dart-only UI and logic; no custom Kotlin/Java app code).

## Requirements & Permissions

Declared in [`android/app/src/main/AndroidManifest.xml`](android/app/src/main/AndroidManifest.xml):

| Permission | Purpose |
| --- | --- |
| `ACCESS_FINE_LOCATION` | Required by Android to receive Wi-Fi scan results containing BSSID/SSID. |
| `ACCESS_COARSE_LOCATION` | Paired location permission for Wi-Fi scanning compatibility across Android versions. |
| `ACCESS_WIFI_STATE` | Read current Wi-Fi state and scan results. |
| `CHANGE_WIFI_STATE` | Trigger active Wi-Fi scans (`startScan`). |
| `NEARBY_WIFI_DEVICES` | Required on Android 13+ (API 33+). **Do not add `neverForLocation`**, or Android 13+ will strip location-gated BSSID/SSID access. |

Location Services must also be enabled on the device at runtime for Wi-Fi scan results to return AP entries.

## Android Wi-Fi Scan Throttling

Starting with Android 9 (API 28), foreground apps are throttled to **4 Wi-Fi scans per 2 minutes**.

When mapping multiple rooms quickly:
1. Enable **Developer Options** on the Android device (Settings → About phone → tap Build number 7 times).
2. Open **Settings → System → Developer options → Wi-Fi scan throttling** and turn it **off**.
3. If throttling is left on, the app surfaces a cooldown indicator when Android rejects extra scans.

## Packages

Installed via `flutter pub add`:

- `wifi_scan: ^0.5.0` (resolved `0.5.0`)
- `permission_handler: ^13.1.1` (resolved `13.1.1`)
- `geolocator: ^14.2.0` (resolved `14.2.0`)
- `device_info_plus: ^13.3.0` (resolved `13.3.0`)
- `path_provider: ^2.1.7` (resolved `2.1.7`)
- `share_plus: ^13.3.1` (resolved `13.3.1`)
- `shared_preferences: ^2.5.6` (resolved `2.5.6`)

## Build & Run

```bash
cd mobile
flutter pub get
flutter analyze
flutter run          # requires a connected Android device/emulator and Android SDK
flutter build apk --debug
```

### Local Toolchain Notes

- Flutter binary: `/opt/homebrew/share/flutter/bin/flutter` (symlinked at `/opt/homebrew/bin/flutter`)
- Android build requires an Android SDK (`sdkmanager` / `ANDROID_HOME`). If only `adb` is installed on the host, install Android Studio or Android command-line tools before running `flutter build apk` or `flutter run`.
- Startup window background is set to `#0F1115` (`res/values/colors.xml`) to match the forced dark theme and avoid a white launch flash.
