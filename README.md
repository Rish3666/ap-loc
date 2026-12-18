# ap-loc
Multi-floor indoor positioning using existing Wi-Fi BSSIDs and RSSI telemetry - no additional hardware.

## Monorepo Layout

| Directory | Description | Status |
| --- | --- | --- |
| `mobile/` | Flutter (Dart) Android-first Wi-Fi mapper and live tracker | Phase 1 |
| `backend/` | Localization API (FastAPI or Rust Axum) | Phase 2+ placeholder |
| `web/` | Student web dashboard | Phase 2+ placeholder |
| `data/` | CSV schema documentation and synthetic sample | Active (`*.csv` dumps ignored) |

## Phase 1 Scope — Android Wi-Fi BSSID CSV Mapper

Phase 1 delivers a minimal, dark-mode Android app (`mobile/`) for walking a campus building and logging labeled Wi-Fi scans to local CSV:

- Checks Precise Location permission and the system Location toggle before scanning.
- Triggers fresh scans via `wifi_scan` (`WiFiScan.instance`) rather than returning stale caches, with cooldown feedback for Android foreground throttling.
- Appends every detected AP per scan tap to an app-private CSV grouped by `scan_id`.
- Persists `Building` and `Floor` across scans, with quick `Room` and optional `Spot` (`center`/`door`/`corner`), `1x`/`3x` burst mode, `Undo`, `Export` via the Android share sheet, and a recent-scan preview list.
- Reserves a clean `Live` tab placeholder for Phase 2.

## Phase 2 Preview — Live Track

Phase 2 will use the collected `data/` fingerprints to power on-device/API `Live Track` positioning:

- **Strongest-AP lookup** baseline (fast room/floor estimate from the strongest 5 GHz/2.4 GHz BSSID).
- **Optional k-NN fingerprinting** leveraging full `scan_id`-grouped RSSI vectors.
- Backend localization service (`backend/`) and student web dashboard (`web/`).

## CSV Header Contract

Every exported CSV uses this exact 11-column header (see [`data/README.md`](data/README.md) and [`data/sample_schema.csv`](data/sample_schema.csv)):

```csv
scan_id,timestamp_ms,device_model,building,floor,room,spot,ssid,bssid,rssi_dbm,freq_mhz
```

Each tap writes one row per detected access point sharing the same `scan_id`, supporting both Strongest-AP lookup and k-NN vector fingerprinting without changing the schema.

## Android Mapping Phone Tip

Android enforces foreground Wi-Fi scan throttling (4 scans per 2 minutes) by default. On a dedicated mapping phone, you can disable it during data collection:

**Settings → System → Developer options → Wi-Fi scan throttling → Off**

Do not commit raw campus Wi-Fi CSV dumps to this repository; only `data/sample_schema.csv` is tracked.
