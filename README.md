# ap-loc
Multi-floor indoor positioning using existing Wi-Fi BSSIDs and RSSI telemetry - no additional hardware.

## Monorepo Layout

| Directory | Description | Status |
| --- | --- | --- |
| `mobile/` | Flutter (Dart) Android-first Wi-Fi mapper and direct-Supabase Live tracker | Active (`v0.0.4`) |
| `supabase/` | Single-table SQL (`survey_scans` + live `access_points` view with `ssid`) & RLS | Live (`pro loc tra`) |
| `web/` | Student web dashboard | Placeholder |
| `data/` | CSV schema documentation and synthetic sample | Active (`*.csv` dumps ignored) |

## Features (`v0.0.4`)

- **Map tab (offline-first CSV logger + Supabase sync):**
  - Checks Precise Location permission and the system Location toggle before scanning.
  - Triggers fresh scans via `wifi_scan` (`WiFiScan.instance`) with cooldown feedback for Android foreground throttling.
  - Appends every detected AP per tap to an app-private CSV grouped by `scan_id`, then syncs directly to Supabase `public.survey_scans` (`Synced` / `Saved offline`).
  - Persists `Building` and `Floor`, quick `Room` input (defaults `spot` to `center`), `1x`/`3x` burst mode, `Undo`, `Export`, and a recent-scan preview list.
- **Live tab (direct Supabase room lookup):**
  - Scans visible APs and queries Supabase `public.access_points` using only the publishable key (`sb_publishable_...`).
  - Prioritizes 5 GHz (`freq_mhz >= 5000`) known BSSIDs over 2.4 GHz and scores confidence (`High` / `Medium` / `Low`) from the top-1 vs top-2 RSSI margin (`>= 10 dBm` = `High`).

## Supabase Architecture (Single Table, No Separate Backend Needed)

- **`public.survey_scans` is the single table** storing all raw scans (`ssid`, `bssid`, `rssi_dbm`, `freq_mhz`, `building`, `floor`, `room`, `spot`).
- **`public.access_points` is a live SQL view** (`security_invoker = true`) computed directly from `public.survey_scans` with `ssid` and every scanned room (`>= 1` scan)—zero sync lag.
- Mobile connects directly over PostgREST using only `sb_publishable_...` (`Prefer: return=minimal` on inserts) and auto-retries offline scans queued locally.
- See [`supabase/README.md`](supabase/README.md) for migration and security details.

## CSV Header Contract

Every exported CSV uses this exact 11-column header (see [`data/README.md`](data/README.md) and [`data/sample_schema.csv`](data/sample_schema.csv)):

```csv
scan_id,timestamp_ms,device_model,building,floor,room,spot,ssid,bssid,rssi_dbm,freq_mhz
```

## Releases

- **Download APK:** [GitHub Releases](https://github.com/Rish3666/ap-loc/releases) (`campus-mapper-0.0.4.apk` + `.sha256` checksum)
- **Build status & logs:** [GitHub Actions](https://github.com/Rish3666/ap-loc/actions)

Pushing a `v*` tag triggers [`.github/workflows/android-release.yml`](.github/workflows/android-release.yml) to run `flutter analyze`, `flutter test`, build the Android release APK + SHA-256 checksum, and publish a GitHub Release (~4–8 minutes per run).

To install on Android: download the `.apk`, enable **Install unknown apps** for your browser or file manager, grant **Precise Location** + **Nearby Wi-Fi Devices**, and ensure system **Location** is turned on.

## Android Mapping Phone Tip

Android enforces foreground Wi-Fi scan throttling (4 scans per 2 minutes) by default. On a dedicated mapping phone, you can disable it during data collection:

**Settings → System → Developer options → Wi-Fi scan throttling → Off**

Do not commit raw campus Wi-Fi CSV dumps or secret API keys to this repository; only `data/sample_schema.csv` is tracked.
