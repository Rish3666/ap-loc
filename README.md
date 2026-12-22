# ap-loc

Multi-floor indoor professor locator built on existing campus Wi-Fi BSSID/RSSI telemetry — no additional hardware. Three Android apps share one hosted Supabase backend (`pro loc tra`, `eu-west-1`, Postgres 17) and install side by side.

## Monorepo Layout

| Directory | Description | Status |
| --- | --- | --- |
| `mobile/` | **Campus Mapper** — Flutter (Dart) Android-first Wi-Fi survey logger and direct-Supabase Live tracker (`edu.campus.campus_mapper`) | Active (`v0.0.5`) |
| `knock/` | **PinHere** — Flutter (Dart) professor app (`edu.woxsen.knock`): auth, sharing control, pause, availability, note, live room tracking | Active (`knock-v0.0.14`) |
| `knockit/` | **PinWhere** — Kotlin + Jetpack Compose + Haze student app (`app.knockit`): liquid-glass UI, live Realtime feed, floor explorer, updater | Active (`knockit-v0.0.10`, pre-release) |
| `supabase/` | SQL migrations for `survey_scans`, the live `access_points` view, `faculty_locations`, and the `locate_room` RPC | Live (`pro loc tra`) |
| `scripts/` | Offline model export (`export_model.py`) & timetable sync (`import_timetable.py`) | Active |
| `data/` | CSV schema documentation and synthetic sample (`*.csv` dumps ignored) | Active |
| `docs/` | Work log, database/model spec, roadmap, and release/signing runbook | Active |

## Apps

### Campus Mapper (`mobile/`, `v0.0.5`)

- **Map tab (offline-first CSV logger + Supabase sync):**
  - Checks Precise Location permission and the system Location toggle before scanning.
  - Triggers fresh scans via `wifi_scan` with cooldown feedback for Android foreground throttling.
  - Appends every detected AP per tap to an app-private CSV grouped by `scan_id`, then syncs directly to Supabase `public.survey_scans` (`Synced` / `Saved offline`).
  - Persists `Building` and `Floor`, quick `Room` input (defaults `spot` to `center`), `1x`/`3x` burst mode, `Undo`, `Export`, and a recent-scan preview list.
- **Live tab (direct Supabase room lookup):**
  - Scans visible APs and queries Supabase `public.access_points` using only the publishable key (`sb_publishable_...`).
  - Prioritizes 5 GHz (`freq_mhz >= 5000`) known BSSIDs over 2.4 GHz and scores confidence (`High` / `Medium` / `Low`) from the top-1 vs top-2 RSSI margin (`>= 10 dBm` = `High`).

### PinHere (`knock/`, `knock-v0.0.14`)

- Standalone Flutter Android app (`edu.woxsen.knock`, launcher label **`PinHere`**).
- Supabase Auth (any valid email, in-app 6–8 digit sign-up OTP verification, in-app 6-digit password reset OTP), automatic profile restore on sign-in, and OLED Dark / Morning / System themes.
- Swipable `Home` ↔ `Settings` floating glass bottom nav, swipable drag-scrub `Availability` pill (`Free`, `Busy`, `In class`, `Off duty`), Sharing toggle, custom Pause sheet, auto-saving note, auto-off time, and direct Android battery settings.
- Fast `1s` foreground tracking loop via the `locate_room` Supabase RPC with an offline `Cent-Med Cosine powed_e` `RoomLocalizer` fallback and Android foreground service.
- Upserts the 12-column `public.faculty_locations` row (`building`/`floor`/`room` set to `null` when paused or sharing off).
- Permanent release-keystore signing from `knock-v0.0.10+` and GitHub Releases in-app updater (`knock-v*`, `PinHere-v*.apk`).

### PinWhere (`knockit/`, `knockit-v0.0.10`)

- Native Kotlin student app (`app.knockit`, launcher label **`PinWhere`**) with a liquid-glass design system (Haze blur, OLED Dark + Morning Glass Light + System themes).
- Swipable `Live` | `Floors` | `Settings` `HorizontalPager` synced continuously to the floating liquid-glass bottom nav bar.
- Live professor feed over Supabase Realtime Phoenix WebSocket (`postgres_changes`) + 1s REST fallback polling, search, swipable dynamic floor capsules (`All | G | 1 | 2 | 3 | 4`), and pinning.
- Persistent real **Last Location** shown on both faculty cards and detail sheets whenever a professor's location is not currently confirmed (both sharing ON with unknown location and sharing OFF/paused).
- Room catalog and Floor Explorer cover both **Law-block** (34 rooms) and **New-block** (39 rooms) across floors `0`–`4` with a swipable building selector and expandable accordions; in-app GitHub Releases updater (`knockit-v*`, `PinWhere-v*.apk`) with permanent release-keystore signing.

## Supabase Architecture (Direct PostgREST, No Separate Backend)

- **`public.survey_scans`** is the single raw survey table (`ssid`, `bssid`, `rssi_dbm`, `freq_mhz`, `building`, `floor`, `room`, `spot`) with indexes for BSSID and room lookup.
- **`public.access_points`** is a live SQL view (`security_invoker = true`) computed directly from `public.survey_scans` with `ssid` and every scanned room (`>= 1` scan) — zero sync lag.
- **`public.faculty_locations`** holds the live professor feed (12 columns; nullable `building`/`floor`/`room` when off or paused, plus `availability` and `note`), with public read, owner-scoped authenticated writes via `auth.uid()`, and `supabase_realtime` enabled.
- **`public.locate_room(p_scans jsonb)`** implements `Cent-Med Cosine powed_e` over `public.survey_scans` for live scans; **PinHere** falls back to its bundled offline model if the RPC is unreachable.
- Mobile clients connect directly over HTTPS PostgREST using only the publishable key (`sb_publishable_...`).
- See [`supabase/README.md`](supabase/README.md) for migrations and security details, and [`docs/DATABASE_AND_MODEL.md`](docs/DATABASE_AND_MODEL.md) for the full schema and model spec.

## Localization Model

The exported **`Cent-Med Cosine powed_e`** model groups virtual SSIDs by `bssid[:16]` (max RSSI across 2.4/5 GHz), builds per-room median-dBm centroids with `-100 dBm` imputation, and ranks by cosine similarity after the `powed` transform. It scores **96/102 (94.1%) room** and **101/102 (99.0%) floor** under strict leave-one-scan-out validation. The zero-PII artifact is tracked at `mobile/assets/room_model.json` and `knock/assets/room_model.json`, reproducible via `scripts/export_model.py`.

## CSV Header Contract

Every exported CSV uses this exact 11-column header (see [`data/README.md`](data/README.md) and [`data/sample_schema.csv`](data/sample_schema.csv)):

```csv
scan_id,timestamp_ms,device_model,building,floor,room,spot,ssid,bssid,rssi_dbm,freq_mhz
```

## Releases

- **Releases page:** [GitHub Releases](https://github.com/Rish3666/ap-loc/releases) (APK + `.sha256` checksums)
- **CI status & logs:** [GitHub Actions](https://github.com/Rish3666/ap-loc/actions)

| App | Tag Prefix | Latest Tag | APK Asset |
| --- | --- | --- | --- |
| Campus Mapper | `v0.0.x` | `v0.0.5` | `campus-mapper-0.0.5.apk` |
| **PinHere** | `knock-v*` | `knock-v0.0.14` | `PinHere-v0.0.14.apk` |
| **PinWhere** | `knockit-v*` | `knockit-v0.0.10` | `PinWhere-v0.0.10.apk` |

Pushing a matching tag triggers the app's workflow to run analysis/tests, build the release APK + SHA-256 checksum, and publish a GitHub Release (~4–8 minutes per run). See [`docs/RELEASE_AND_SIGNING.md`](docs/RELEASE_AND_SIGNING.md) for signing and publishing details.

To install on Android: download the `.apk`, enable **Install unknown apps** for your browser or file manager, and grant the requested permissions. For Campus Mapper, enable **Precise Location** + **Nearby Wi-Fi Devices** and ensure system **Location** is on. Both **PinHere** (`knock-v0.0.10+`) and **PinWhere** (`knockit-v0.0.3+`) use permanent release signing so future in-app updates install seamlessly in-place.

## Android Mapping Phone Tip

Android enforces foreground Wi-Fi scan throttling (4 scans per 2 minutes) by default. On a dedicated mapping phone, you can disable it during data collection:

**Settings → System → Developer options → Wi-Fi scan throttling → Off**

Do not commit raw campus Wi-Fi CSV dumps or secret API keys to this repository; only `data/sample_schema.csv` is tracked.
