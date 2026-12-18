# Campus Mapper (`ap-loc`)

## What This Is

An Android-first Flutter utility that maps multi-floor indoor spaces using existing Wi-Fi access point BSSIDs and RSSI signal levels—no extra hardware required. Field mappers walk room by room to log clean, labeled Wi-Fi scans to an on-device CSV dataset (`Map` tab), preparing the ground-truth fingerprint map for Phase 2 live indoor localization (`Live` tab), backend API, and student web dashboard.

## Core Value

Every tap of `Scan` captures a **fresh, uncached, properly labeled** Wi-Fi scan (all detected APs, grouped by `scan_id`) into a valid local CSV file with zero friction and zero jargon.

## Requirements

### Validated

(None yet — Phase 1 implementation pending)

### Active

- [ ] **P1-01 (No Custom Native Code):** Android-first Flutter (Dart) mobile app; zero custom Kotlin or Java application code written by us (only Flutter's generated scaffolding, `AndroidManifest.xml`, and `res/` dark launch background).
- [ ] **P1-02 (Permission & Toggle Guard):** Verify Precise Location permission and system Location toggle before every scan; show an inline dark fix banner with direct action buttons when either is missing/disabled.
- [ ] **P1-03 (Fresh Scan Pipeline):** Trigger real fresh scans via `WiFiScan.instance` (`startScan`, `canStartScan`, `canGetScannedResults`, `onScannedResultsAvailable`, `getScannedResults`), never silently reading stale cached results; disable `Scan` while waiting; handle Android's 4 scans / 2 min foreground throttling with a visible cooldown countdown and short tip (`Developer Options -> Wi-Fi scan throttling`).
- [ ] **P1-04 (CSV Schema & Local Storage):** Append all detected APs per scan to an app-private CSV file using the exact 11-column header: `scan_id,timestamp_ms,device_model,building,floor,room,spot,ssid,bssid,rssi_dbm,freq_mhz`, where `scan_id` groups every AP row from one scan (supporting Strongest-AP now and k-NN in Phase 2).
- [ ] **P1-05 (Mapping UX):** Persist sticky `Building` and `Floor`; quick-edit `Room` and optional `Spot` (`center` / `door` / `corner`); bottom thumb-zone primary `Scan` button (≥48dp, target 56dp); optional `1x`/`3x` burst toggle; instant compact post-scan readout (`14 saved · 5 GHz A4:2B:8C · -54 dBm`); `Undo` last scan; `Export` CSV via Android share sheet; virtualized `ListView.builder` recent scan preview (SSID, BSSID, band 2.4/5 GHz, dBm).
- [ ] **P1-06 (Phase 2 Placeholder):** Clean `Live` tab route (`Map` / `Live` tabs) with minimal placeholder state and no bloat.
- [ ] **P1-07 (Strict Dark Mode & Zero-Jargon UI):** Force `ThemeMode.dark` (no light theme, no theme toggle); minimal chrome; plain labels; monospace telemetry (`BSSID`, `dBm`, `freq_mhz`, `scan_id`); vector Material icons only; `SafeArea` + responsive compact/wide spacing.

### Out of Scope

- **Custom Kotlin/Java code** — Rejected by architecture mandate; Flutter plugins (`wifi_scan`, `permission_handler`, `geolocator`, `device_info_plus`, `path_provider`, `share_plus`, `shared_preferences`) cover all native calls.
- **Light theme or theme switcher** — Strict dark mode only (`#0F1115` canvas) for low glare and OLED efficiency during field walks.
- **Live localization logic, backend API, and web dashboard** — Deferred to Phase 2 (`backend/`, `web/`, and `Live` tab implementation) once real CSV survey data exists.
- **Cloud sync, auth, or analytics** — Phase 1 is 100% offline-first; CSV leaves the device only when the user taps `Export`.
- **iOS Wi-Fi BSSID scanning** — Out of scope; Android-first because Apple restricts raw Wi-Fi scan APIs.
- **Decorative dashboards, charts, marketing copy, or onboarding tours** — Violates the ultra-clean, zero-jargon utility mandate.

## Context

- Monorepo layout: `mobile/` (Flutter Android-first app), `backend/` (future FastAPI or Rust Axum API), `web/` (future student web dashboard), `data/` (CSV schema docs + synthetic `sample_schema.csv`; raw dumps gitignored).
- Android 9+ enforces foreground Wi-Fi scan throttling (4 scans per 2 minutes per app). Field mappers can disable this in `Developer Options -> Wi-Fi scan throttling`.
- Android 13+ requires `NEARBY_WIFI_DEVICES` (without `neverForLocation` flag, so BSSID/SSID reads continue working alongside `ACCESS_FINE_LOCATION`).
- On-device CSV files must be kept private inside app storage until explicitly shared via Android's share sheet.

## Constraints

- **Tech stack**: Flutter (Dart) only — no custom Kotlin or Java application code.
- **Platform**: Android-first (Material 3 dark foundation, 48dp minimum touch targets, edge-to-edge safe areas).
- **Wi-Fi API**: Must use `wifi_scan` (`^0.5.0`) fresh-scan flow (`startScan` + `onScannedResultsAvailable` + `getScannedResults`) with explicit `canStartScan` / `canGetScannedResults` gating.
- **Data contract**: Exact 11-column CSV header and UTF-8 comma-separated escaping (`SSID` may contain commas, quotes, or unicode).
- **Privacy**: Raw campus CSV files are never committed to Git or uploaded automatically.
- **UI**: Strictly dark mode (`ThemeMode.dark`), minimal chrome, zero jargon, monospace telemetry, vector Material icons only.

## Key Decisions

| Decision | Rationale | Outcome |
|----------|-----------|---------|
| Flutter (Dart) only — zero custom Kotlin/Java | Reduces native maintenance and keeps all app logic testable in Dart | — Pending |
| Force `ThemeMode.dark` (`#0F1115` / `#181B22`) | OLED battery savings, low glare in dim corridors/lecture halls, single verified contrast matrix | — Pending |
| `scan_id` groups every AP row per tap | Single CSV supports both Strongest-AP lookup and Phase 2 k-NN vector fingerprinting | — Pending |
| Local app-private CSV + manual Android share sheet export | Offline-first field reliability, zero backend dependency in Phase 1, explicit user privacy control | — Pending |
| Minimal 2-tab shell (`Map`, `Live`) | Primary task (`Map`) stays front-and-center while reserving clean navigation for Phase 2 | — Pending |
| Burst mode `1x` / `3x` toggle | Allows averaging/multiple fingerprints at a spot without repeated tapping (respects throttle cooldowns) | — Pending |

---
*Last updated: 2026-12-19 after initial Phase 1 specification*
