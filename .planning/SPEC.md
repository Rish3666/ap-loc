# Phase 1: Mapper Mode CSV Logger — Specification

**Created:** 2026-12-19
**Ambiguity score:** 0.10 (gate: ≤ 0.20)
**Requirements:** 9 locked

## Goal

Enable a field mapper on an Android phone to capture fresh, uncached, labeled Wi-Fi scans (`scan_id`-grouped, all detected APs) into an app-private CSV file with one thumb-zone `Scan` tap, instant factual readout, undo, and share-sheet export—using Flutter (Dart) only and a strict dark-mode, zero-jargon UI.

## Background

The repository is a greenfield monorepo (`ap-loc`) with `mobile/`, `backend/`, `web/`, and `data/` folders prepared. No Wi-Fi logger UI, scan service, CSV storage layer, or localization engine exists yet. Phase 1 builds the offline Android data-collection tool required before Phase 2 (`Live` tracking + backend API + web dashboard) can be trained or evaluated on real campus scans.

## Requirements

1. **Dart-Only Flutter Implementation** (`P1-01`)
   - Current: No app logic exists in `mobile/lib/`.
   - Target: All application logic, state, services, models, and UI live in Dart under `mobile/lib/`. Zero custom Kotlin or Java application code is added (only generated Flutter scaffolding, `AndroidManifest.xml` permissions/label, and dark launch background resource).
   - Acceptance: `git diff` / file audit shows no hand-written `.kt` or `.java` source files implementing app logic.

2. **Permission & Location Toggle Guard** (`P1-02`)
   - Current: No runtime permission or system Location check exists.
   - Target: Before scanning (and on screen resume), check Precise Location permission (`ACCESS_FINE_LOCATION` + `NEARBY_WIFI_DEVICES` on Android 13+ where applicable) AND system Location service status (`geolocator` service check). If either is missing/off, render a compact inline dark banner with muted coral accent (`#F07B72`), vector icon, plain short label, and direct fix action button (`Allow` / `Settings` / `Turn on`). `Scan` stays disabled until both checks pass.
   - Acceptance: Denied permission shows `Location access needed` with working fix button; permanently denied offers `Settings`; Location toggle off shows `Location is off` with button opening Android Location settings; restoring both clears the banner and enables `Scan`.

3. **Fresh Scan Pipeline (No Stale Cache)** (`P1-03`)
   - Current: No `WiFiScan.instance` integration exists.
   - Target: Use `WiFiScan.instance` to gate with `canStartScan` and `canGetScannedResults`, trigger `startScan()`, subscribe to `onScannedResultsAvailable`, and call `getScannedResults()` only after the fresh scan event completes (with a safe timeout so the UI never hangs). Disable `Scan` while a scan is in flight and show a subtle inline progress state (`Scanning…`). Do NOT silently fall back to cached results without marking/rejecting stale data; never save an old cached list as a fresh scan.
   - Acceptance: Automated unit test with mocked scan gateway confirms `Scan` is disabled during wait, stale pre-event results are not saved, `getScannedResults()` runs only after fresh availability callback, and timeout restores the UI with a short error notice.

4. **Android Scan Throttling & Cooldown** (`P1-03b`)
   - Current: No throttle handling exists.
   - Target: Track Android's 4 scans / 2 minutes foreground limit (and handle `CanStartScan.no` / `failed` / rate-limit responses cleanly). When throttled or cooling down, disable `Scan`, display a live countdown (`Wait 42s`) in warm amber (`#E8A849`), and show the short tip: `Developer Options -> Wi-Fi scan throttling`.
   - Acceptance: Hitting `CanStartScan` throttle state (or triggering 4 scans inside 2 minutes when unthrottled mode is off) shows live ticking cooldown countdown, disables `Scan`, displays the exact short tip, and re-enables `Scan` at `0s`.

5. **CSV Schema & Atomic Local Storage** (`P1-04`)
   - Current: No CSV writer or persistence exists.
   - Target: Store survey data in an app-private file (via `path_provider`, e.g. `campus_wifi_scans.csv`) with exact header row:
     `scan_id,timestamp_ms,device_model,building,floor,room,spot,ssid,bssid,rssi_dbm,freq_mhz`
     - `scan_id`: unique per scan tap (stable ID grouping every AP row in that scan; UUID or timestamp+counter string, rendered in monospace where shown).
     - `timestamp_ms`: epoch milliseconds (integer).
     - `device_model`: hardware model from `device_info_plus` (no PII).
     - `building`, `floor`, `room`: trimmed text labels.
     - `spot`: optional (`""`, `center`, `door`, or `corner`).
     - `ssid`, `bssid`: raw AP values (CSV-escaped if containing `,`, `"`, or newlines; lowercase or normalized colon-hex BSSID preserved consistently).
     - `rssi_dbm`, `freq_mhz`: integer telemetry values.
     - Write ALL detected APs per scan (both 2.4 GHz and 5 GHz / 6 GHz if returned). Never silently drop weak APs.
     - Ensure header is written once on file creation or after clearing. Flush/write atomically where practical to prevent torn lines.
   - Acceptance: Unit test confirms exact header string, proper RFC 4180 CSV escaping for commas/quotes/unicode in SSIDs, identical `scan_id` across all APs of one scan, distinct `scan_id` across consecutive scans, and all AP rows persisted across app restart.

6. **Sticky Context & Fast Labeling** (`P1-05a`)
   - Current: No form state or persistence exists.
   - Target: Persist `Building` and `Floor` across restarts via `shared_preferences`. Provide fast `Room` input and optional `Spot` quick chips (`center`, `door`, `corner`, tap again to deselect). Validate that `Building`, `Floor`, and `Room` are non-empty before saving a scan (show compact inline error if blank).
   - Acceptance: Kill/relaunch preserves `Building` and `Floor`; `Room` updates quickly; `Spot` toggles on/off cleanly; tapping `Scan` with an empty required field focuses/flags the field instead of writing blank labels.

7. **Thumb-Zone Controls, Burst Mode, Readout, Undo & Export** (`P1-05b`)
   - Current: No mapping controls exist.
   - Target:
     - Anchored bottom thumb-zone primary `Scan` button (full-width or prominent primary, height 56dp, min touch target ≥48dp) with haptic confirmation on tap/complete.
     - Optional `1x` / `3x` burst toggle (`48dp` target height). In `3x` mode, run 3 sequential fresh scans (each with its own `scan_id`, spaced safely and respecting throttle; cancel cleanly on leave/error/throttle).
     - Instant post-scan compact factual readout line: `<count> saved · 5 GHz <BSSID_prefix> · <rssi> dBm` (if no 5 GHz AP present in scan, show strongest detected band instead, e.g. `11 saved · 2.4 GHz A4:2B:8C · -62 dBm`; if 0 APs detected, show `0 APs found`).
     - `Undo` action removes ALL rows matching the most recent `scan_id` from the CSV and updates the preview/readout cleanly (only enabled when at least one scan exists; shows brief confirmation snackbar/status or inline count update).
     - `Export` action opens the native Android share sheet (`share_plus`) with the CSV file (`text/csv`). Disabled or gives short `No scans yet` notice when CSV has no data rows.
   - Acceptance: Unit tests confirm `Undo` deletes every row of the last `scan_id` without corrupting earlier scans or the header; `1x`/`3x` burst triggers 1 vs 3 sequential scans with distinct `scan_id`s; post-scan readout correctly picks strongest 5 GHz AP prefix (first 3 octets, e.g. `A4:2B:8C`) or falls back to strongest AP overall; `Export` invokes share sheet with the populated CSV path.

8. **Virtualized Recent Scan Preview** (`P1-05c`)
   - Current: No scan list exists.
   - Target: Render the most recent scan's AP list sorted by strongest RSSI descending using `ListView.builder` (fixed `itemExtent` for smooth 60fps scrolling, `const` leaf widgets). Each row displays SSID (or `(hidden)` when empty), monospace BSSID, band label (`2.4` / `5` / `6 GHz` derived from `freq_mhz`), and monospace RSSI (`-54 dBm`) with semantic color + contrast (emerald `#3FB896` for `-30` to `-60`, neutral `#9AA2B1` for `-61` to `-75`, amber `#E8A849` for `≤ -76`). No `ListView(children: ...)` or `SingleChildScrollView` wrapping full AP lists.
   - Acceptance: Widget test renders 0, 1, and 100+ AP rows via `ListView.builder` without overflow at 360dp width and 200% font scale; hidden SSIDs render `(hidden)`; band mapping matches `freq_mhz` (`2400–2499 → 2.4 GHz`, `5000–5924 → 5 GHz`, `5925–7125 → 6 GHz`).

9. **Minimal `Live` Tab Placeholder** (`P1-06`)
   - Current: No navigation shell exists.
   - Target: Bottom navigation bar with exactly 2 destinations: `Map` and `Live`. `Live` renders a clean dark placeholder (`Live tracking` / `Coming next`) with no broken buttons, no fake numbers, and no bloat.
   - Acceptance: Tapping `Map` and `Live` switches views cleanly without losing `Map` state or active scan subscriptions.

## Boundaries

**In scope:**
- Android-first Flutter app (`mobile/`) Phase 1 implementation in Dart.
- Strict dark-mode Material 3 theme matching `UI-SPEC.md`.
- Permission + Location toggle guard with inline fix banner.
- Fresh `WiFiScan.instance` pipeline + throttling cooldown countdown.
- Local CSV append, atomic write safety, `Undo` last `scan_id`, `Export` via share sheet.
- Sticky `Building` / `Floor`, quick `Room` / optional `Spot` chips, `1x` / `3x` burst toggle.
- Instant post-scan compact readout and virtualized `ListView.builder` AP preview.
- Minimal `Live` placeholder tab.
- Unit & widget tests for CSV writer/undo, scan gating/cooldown, readout formatter, and core UI states.

**Out of scope:**
- Custom Kotlin or Java application code — forbidden by project constraint.
- Light theme or theme toggle — strict dark mode only.
- Live positioning algorithm (Strongest-AP / k-NN), backend server (`backend/`), or web client (`web/`) — Phase 2.
- Automatic cloud upload, login, or telemetry analytics — offline-first privacy rule.
- Floorplan image overlays or indoor map drawing — deferred beyond Phase 1.
- iOS support / App Store Wi-Fi entitlements — Android-first.

## Constraints

- **No Kotlin/Java app code** — Dart + vetted Flutter plugins only.
- **Exact CSV header** — `scan_id,timestamp_ms,device_model,building,floor,room,spot,ssid,bssid,rssi_dbm,freq_mhz`.
- **Fresh scans only** — never silently save stale cached scan results.
- **Strict dark mode** — `ThemeMode.dark`, Canvas `#0F1115`, Surface `#181B22`, Hairline `#2A2F3A`, Text `#EAECEF` / `#9AA2B1`, Verified accents `#3FB896` / `#E8A849` / `#F07B72`.
- **Zero-jargon UI** — plain labels, minimal chrome, no decorative stat cards, no marketing copy.
- **Performance & Accessibility** — `ListView.builder`, `const` widgets, ≥48dp targets, ≥8–12dp gaps, monospace telemetry, `SafeArea`, responsive compact/wide spacing, vector Material icons only.
- **Lifecycle safety** — cancel all `StreamSubscription`s, timers, and `TextEditingController`s in `dispose()`; guard async `setState` / notifier updates against unmounted widgets.

## Acceptance Criteria

- [ ] Zero hand-written Kotlin or Java application files exist in `mobile/`.
- [ ] `ThemeMode.dark` is forced; no light theme or theme switcher exists.
- [ ] Missing Precise Location permission renders inline dark fix banner with action button and disables `Scan`.
- [ ] Disabled system Location toggle renders inline dark fix banner with action button and disables `Scan`.
- [ ] `WiFiScan.instance` flow checks `canStartScan` / `canGetScannedResults`, calls `startScan`, waits for `onScannedResultsAvailable`, and calls `getScannedResults()` only after fresh availability.
- [ ] `Scan` is disabled while scanning and while in throttle cooldown; cooldown displays ticking countdown (`Wait Xs`) and `Developer Options -> Wi-Fi scan throttling`.
- [ ] CSV file starts with exact 11-column header and appends ALL detected APs per scan grouped by `scan_id`.
- [ ] SSIDs containing commas, quotes, or unicode are properly RFC 4180 CSV-escaped.
- [ ] `Building` and `Floor` persist across app restarts; `Spot` supports `center`, `door`, `corner` (optional).
- [ ] `1x` / `3x` burst toggle executes 1 vs 3 sequential fresh scans with distinct `scan_id`s and cancels cleanly if throttled or aborted.
- [ ] Post-scan readout displays saved AP count + strongest 5 GHz BSSID prefix & dBm (or strongest overall fallback when no 5 GHz AP exists).
- [ ] `Undo` removes all rows matching the last `scan_id` while preserving earlier scans and header row.
- [ ] `Export` opens Android share sheet with the local CSV file.
- [ ] Recent AP list uses virtualized `ListView.builder` with SSID, monospace BSSID, band (`2.4`/`5`/`6 GHz`), and monospace RSSI (`dBm`).
- [ ] `Live` tab exists as a clean minimal placeholder with zero bloat.
- [ ] `flutter analyze` and `flutter test` pass cleanly.

## Edge Coverage

**Coverage:** 8/8 applicable edges resolved · 0 unresolved

| Category | Requirement | Status | Resolution / Reason |
|----------|-------------|--------|---------------------|
| Permission denied / permanently denied | P1-02 | ✅ covered | Inline banner offers `Allow` (request) and `Settings` (app settings) when permanently denied; `Scan` disabled |
| System Location toggle off | P1-02 | ✅ covered | Checked via service-status check before scan and on app resume; inline banner opens Location settings |
| Scan returns 0 APs | P1-03, P1-04 | ✅ covered | No empty CSV rows appended; readout displays `0 APs found`; `Undo` state unchanged |
| Scan timeout / plugin failure | P1-03 | ✅ covered | Bounded wait timeout re-enables `Scan` and shows short coral error notice; stale cache never saved |
| No 5 GHz AP in scan results | P1-05b | ✅ covered | Readout falls back to strongest AP across all detected bands (`2.4 GHz` / `6 GHz`) |
| Hidden / empty SSID or special CSV chars | P1-04, P1-05c | ✅ covered | CSV stores raw escaped SSID; preview renders `(hidden)` when SSID is blank |
| App closed / interrupted mid-burst (`3x`) | P1-05b | ✅ covered | Each completed scan in the burst is persisted immediately with its own `scan_id`; remaining burst steps cancel safely on `dispose` or throttle |
| Empty CSV on `Undo` or `Export` | P1-05b | ✅ covered | `Undo` disabled when no scans recorded; `Export` disabled (or brief `No scans yet` notice) when CSV has zero data rows |

## Prohibitions (must-NOT)

**Coverage:** 6/6 applicable prohibitions resolved · 0 unresolved

| Prohibition (must-NOT statement) | Requirement | Status | Verification / Reason |
|----------------------------------|-------------|--------|------------------------|
| MUST NOT contain custom Kotlin or Java app logic | P1-01 | resolved | test (repo file check) |
| MUST NOT silently save stale cached scan results as a fresh scan | P1-03 | resolved | test (mocked scan gateway test) |
| MUST NOT ship a light theme, theme toggle, or verbose/jargon chrome | P1-07 | resolved | judgment (UI-SPEC + widget audit) |
| MUST NOT drop AP rows from a scan before writing CSV | P1-04 | resolved | test (CSV writer persists every input AP) |
| MUST NOT corrupt the CSV header or earlier scans when running `Undo` | P1-05b | resolved | test (multi-scan undo unit test) |
| MUST NOT use `ScrollView` + `.map()` or `ListView(children: ...)` for the AP preview list | P1-05c | resolved | test (widget tree contains `ListView.builder` / `SliverList` delegate) |

## Ambiguity Report

| Dimension          | Score | Min  | Status | Notes                                              |
|--------------------|-------|------|--------|----------------------------------------------------|
| Goal Clarity       | 0.94  | 0.75 | ✓      | Exact offline Android CSV mapper outcome locked    |
| Boundary Clarity   | 0.95  | 0.70 | ✓      | Strict Phase 1 vs Phase 2 and Dart-only limits     |
| Constraint Clarity | 0.92  | 0.65 | ✓      | Exact CSV header, palette, and `wifi_scan` rules   |
| Acceptance Criteria| 0.88  | 0.70 | ✓      | 16 binary pass/fail criteria + edge/prohibition    |
| **Ambiguity**      | 0.10  | ≤0.20| ✓      | Pass — ready for discussion/plan/execution         |

## Interview Log

| Round | Perspective    | Question summary                            | Decision locked                                        |
|-------|----------------|---------------------------------------------|--------------------------------------------------------|
| 1     | Researcher     | Stack & native constraints?                 | Flutter (Dart) Android-first; zero custom Kotlin/Java  |
| 2     | Simplifier     | UI density, copy, and theming?              | Strict dark mode, minimal chrome, zero jargon, 2 tabs  |
| 3     | Boundary Keeper| Phase 1 vs Phase 2 split?                   | CSV logger + `Live` placeholder now; API/web later     |
| 4     | Failure Analyst| Scan staleness & Android 4/2min throttling? | Event-gated fresh scan, visible cooldown + tip         |

---

*Phase: 01-mapper-mode*
*Spec created: 2026-12-19*
*Next step: `/gsd-plan-phase 1` — implementation plans consuming `SPEC.md` and `UI-SPEC.md`*
