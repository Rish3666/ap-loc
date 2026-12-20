# Work Log & Completed History

Chronological record of everything completed in `Rish3666/ap-loc` up to **2026-12-20**.

---

## 1. Wave 1 & Wave 2 — Campus Mapper (`mobile/`, Flutter)

- **Environment:** Flutter `3.50.1` / Dart `3.14.0` installed on macOS; local Android SDK `37.0.0` (`platforms;android-36`, `platforms;android-37.0`, `build-tools;36.0.0`, `build-tools;37.0.0`, `ndk;28.2.13676358`, `cmdline-tools;latest`) + JDK 17 configured at `/Users/rishvarma/Library/Android/sdk`.
- **Phase 1 spec & implementation:** Strict dark-mode (`#0F1115`/`#181B22`/`#2A2F3A`), Dart-only, zero-jargon CSV logger (`scan_id,timestamp_ms,device_model,building,floor,room,spot,ssid,bssid,rssi_dbm,freq_mhz`), fresh `WiFiScan.instance` pipeline (`startScan()` → `onScannedResultsAvailable` → `getScannedResults()`), 4-scans/2-min foreground throttle cooldown + tip (`Developer Options -> Wi-Fi scan throttling`), RFC 4180 escaping, atomic `.tmp` + `rename` writes, multi-scan `Undo`, `Export`, `1x`/`3x` burst, virtualized `ListView.builder` AP preview, and `60/60` tests passing.
- **Releases & collaborator updates (`origin/main`):**
  - `8bcc0ed` (`v0.0.1-pre-alpha`): GitHub Actions Android release workflow + `compileSdk = 37` fix for `permission_handler_android` (`49.9 MB` APK).
  - `44020d0`–`6f3f7fa` (`v0.0.2` → `v0.0.5`, collaborator): Direct Supabase sync to single `public.survey_scans` table + live `public.access_points` view, offline retry queue, default `spot = 'center'`, stale scan rejection, and auto-wait throttle during `3x` bursts.

---

## 2. Law-Block Dataset Audit & Algorithm Search

- **Collected data (`public.survey_scans` as of 2026-12-19):** **2,088 rows**, **102 scans**, **34 normalized rooms** (`35` raw strings), **243 unique BSSIDs**, **5 floors (`0`–`4`)**, **1 device model**.
- **Data findings:**
  - Mixed casing: `Law-block` vs `Law-Block` (6 rooms split across floors `2`–`4`), `Computer lab` vs `Computer Lab` (floor 3), typo `Tutotial room 1` (floor 4).
  - Non-campus hotspot noise (`OPPO K13x 5G z43n`, 2 rows) — filtered to 4 campus SSIDs (`WoUniversity Mgmt`, `WoUniversity Students`, `WOU_SMgmt`, `WoU_Students`).
  - `2.4 GHz` provides `78.6%` of rows (`1,586` vs `432` on `5 GHz`) and `100%` room coverage (`34/34` vs `29/34`).
  - `0` rooms had `>1` `spot`; `10/34` rooms had `<3` scans.
- **Swarm algorithm search (~40+ methods, strict leak-free Leave-One-Scan-Out, verified by independent anti-overfitting audit):**
  - Tested Strongest-AP, WKNN (L1/L2/Bray-Curtis/Canberra/Spearman/Cosine), Horus Gaussian/Laplace Naive Bayes + Bernoulli detection, linear/SVM/LogReg/Ridge/Shrinkage-LDA, ExtraTrees/RandomForest/MLP, physical AP grouping (`bssid[:16]` vs Aruba `oct4 & 0x3F`), asymmetric missing-AP penalties, IDF/Fisher weighting, hierarchical Floor→Room, and ensembles.
  - **Winner:** **`Cent-Med Cosine powed_e` on `bssid[:16]`** (`96/102` = **`94.1%` room**, `101/102` = **`99.0%` floor**, **`+5/-0`** vs `Centroid Median L1`, **`95.9 ± 0.3`** under random `±6 dB` phone bias, zero tuned hyperparameters).
  - Heavy ML / probabilistic models all trailed (`59–92/102`) at 2–8 scans/room and degraded far more under offset.
- **Exported offline model (`f047703`):**
  - `scripts/export_model.py` + `mobile/assets/room_model.json` (`18,583 bytes` / `18.1 KiB`, `34` rooms, zero raw scans/PII) + `mobile/lib/services/room_localizer.dart` + `mobile/test/room_localizer_test.dart` (`5/5` passed).
  - **Python ↔ Dart parity check:** `mismatches = 0`, `max_score_diff = 3.331e-16`, strict LOSO `96/102 (94.1%)` room / `101/102 (99.0%)` floor / `99/102 (97.1%)` top-3.

---

## 3. Supabase Schema, Repository Governance & Retired Web PWA

- **Supabase migration (`ce42e43`):** Applied `supabase/migrations/20261219000004_faculty_locations.sql` to `mneisdmohpqxtxcajzgc` with RLS enabled and `supabase_realtime` publication active.
- **MCP config updated:** Both `~/.gemini/antigravity/mcp_config.json` and `~/.gemini/config/mcp_config.json` updated from old inactive project (`jhsgxhotzowzjjoridzy`) to `mneisdmohpqxtxcajzgc`.
- **License strengthened (`254a495`):** `LICENSE.MD` updated to strict **Proprietary — All Rights Reserved** (`Copyright (c) 2026 Farhan Ansari and Rishvarma`).
- **Pre-public secret/PII scan:** Clean (`0` `service_role` keys, `0` JWTs, `0` `.env`/keystores/raw CSVs; only public `sb_publishable_...` key in `mobile/lib/services/supabase_config.dart`).
- **Student web PWA (`998e722`, `24ca19a` — later retired in `1e616c5`):**
  - Built React 19 + TypeScript + Vite 6 + Tailwind CSS v4 + `@supabase/supabase-js ^2.120.1` + PWA styled after `HarshaXR/CAMU-Plus`; deployed live briefly to GitHub Pages (`run 50521663507`).
  - Per user pivot to native Android Kotlin, `web/` and `.github/workflows/deploy-web-pages.yml` were removed (`1e616c5`) and GitHub Pages was disabled via API.

---

## 4. Native Kotlin Student App — `KNOCKIT` (`knockit/`)

- **Commits pushed (`0ff35ba` → `6ffcc7f`):**
  - `0ff35ba`: Gradle `8.14.3` / AGP `8.13.2` / Kotlin `2.2.21` / Compose BOM `2025.12.01` / Haze `1.7.2` / OkHttp `4.12.0` / `kotlinx-serialization-json 1.9.0`, `app.knockit`, `minSdk 26`, `compileSdk/targetSdk 36`, `REQUEST_INSTALL_PACKAGES` + `FileProvider`, adaptive monochrome vector launcher icon.
  - `4926cef`: Data layer (`Models.kt`, `SupabaseConfig.kt`, `SupabaseRealtimeClient.kt` Phoenix WebSocket w/ 25s heartbeat & exponential backoff, `SettingsStore.kt`, `PreviewData.kt`, `FacultyRepository.kt`, 34-room `CampusRoomCatalog`).
  - `3ecf25a`: Liquid-glass design system inspired by `CAMU-Plus` (`Theme.kt` OLED Dark + Morning Glass Light + System, `Glass.kt` Haze blur + specular rims, `Motion.kt` spring specs & haptics, `Header.kt`, scrubbable `NavBar.kt`, draggable `Sheet.kt`, `Splash.kt`, `BlurCounter.kt`, `Controls.kt`), `LiveScreen.kt`, `FacultyCard.kt`, `FacultyDetailSheet.kt`, `FloorsScreen.kt`, `SettingsScreen.kt`, `AppViewModel.kt`, `KnockitRoot.kt`.
  - `4149c24`: In-app GitHub Releases updater (`UpdateChecker.kt`, `UpdateInstaller.kt`, `UpdateAvailableDialog.kt`, strictly filtering `knockit-v*` tags) + `.github/workflows/knockit-release.yml`.
  - `de4b296`: `15/15` JUnit tests (`SupabaseParsingTest`, `FacultyFilterTest`, `UpdateCheckerTest`).
  - `7ca87bf` + `6ffcc7f` (**`knockit-v0.0.2`**): Fixed unreadable `0 live` pill contrast on `FloorsScreen`, hardened Light/Dark pill contrast (`StatusPill`, `SegmentedGlassStrip`, `DANGER` button, Light `confidenceColor`), cleared `DirectionsWalk` deprecation, changed `AppViewModel` to prompt updates on every cold launch (session-only `Later`), bumped `versionCode = 2` / `versionName = "0.0.2"` (`1.51 MiB` R8 APK).
- **Releases published:**
  - `knockit-v0.0.1` (SHA-256 of initial local build: `cd38979f...`, **later overwritten by CI runner's random debug keystore in run `50552...`** — caused install conflict when updating to `v0.0.2`!).
  - `knockit-v0.0.2` (`1,586,089` bytes, SHA-256 `ba4253901129936406a6389e5d0594793deff4d0db116af241ad839affa8fa91`).

---

## 5. Professor App — `KNOCK` (`knock/`, Collaborator on `origin/main`)

Fetched on **2026-12-20** (6 new commits after `6ffcc7f`, up to `9ac105a`):
- `6d738f4` (`knock-v0.0.1`): Standalone Flutter professor app (`edu.woxsen.knock`), `2.8 s` door splash, OLED/Morning/System aurora glass UI, local `@woxsen.edu.in` onboarding.
- `78bea65` (`knock-v0.0.2`): Numeric pause input & `TimePickerEntryMode.input`.
- `2bb9e8a` (`knock-v0.0.3`): Supabase Auth, live `locate_room` tracking, in-app updater.
- `f9e2d27` (`knock-v0.0.4`): Strict auth gate, auto-filled email, 2-mode pause sheet.
- `9ac105a` (`knock-v0.0.5`): GitHub CDN redirects, Navigator-key auto-update sheet, instant availability chips.

---

## 6. `knockit-v0.0.3`, Signing, Schema Alignment & Integration (Landed)

- **`a39fc22` (`knockit-v0.0.3`, pre-release `locopin v0.0.3`):** Rebranded launcher/UI to **`locopin(stu.)`** / `locopin`, added glide-up splash, permanent release keystore (local `~/.config/knockit/knockit-release.jks` + 4 GitHub Actions secrets + `signingConfigs.create("release")`), CI keystore decode/cleanup and no-clobber upload, nullable `faculty_locations` schema (`building`/`floor`/`room`, `availability`, `note`) + UI hidden/offline states + JUnit coverage, and the 5 queued updater fixes.
- **`3f3f7e1`:** Added `docs/WORK_LOG.md`, `docs/DATABASE_AND_MODEL.md`, `docs/KNOCKIT_PLAN.md`, and `docs/RELEASE_AND_SIGNING.md`.
- **`84c8cfb`:** Added and deployed [migration `20261220000005_locate_room_rpc.sql`](../supabase/migrations/20261220000005_locate_room_rpc.sql) — reconciles `faculty_locations` with production (nullable columns, `availability`, `note`, owner-scoped RLS) and defines `public.locate_room(p_scans jsonb)` implementing `Cent-Med Cosine powed_e`.
- **`d89558b`:** Added offline `Cent-Med Cosine powed_e` `RoomLocalizer` fallback to `KNOCK` (`knock/assets/room_model.json`, `knock/lib/core/services/room_localizer.dart`) used when the `locate_room` RPC is unreachable.
- **`c3546e7`:** Rebranded `KNOCK` launcher/APK naming to **`locopin(prof.)`** / `locopin(prof.)-vX.Y.Z.apk` (preserving `knock-v*` tags and legacy asset matching).

## 7. P2 Polish & Docs Reconciliation

- Root `README.md` updated to the three-app architecture and current releases; removed the retired `web/` placeholder.
- `supabase/README.md` updated with migrations 4–5, `faculty_locations`, and `locate_room`.
- `docs/README.md`, `docs/DATABASE_AND_MODEL.md`, `docs/KNOCKIT_PLAN.md`, and `docs/RELEASE_AND_SIGNING.md` updated to match shipped state.
- Cleared deprecation warnings: `Motion.kt` uses `VibrationAttributes.USAGE_TOUCH` on API 33+ (legacy `HAPTIC_FEEDBACK_ENABLED` read only on API <33); workflows upgraded to Node 24 action majors (`checkout@v7`, `setup-java@v6`, `setup-gradle@v6` with `cache-cleanup: on-success`, `upload-artifact@v7`).
- **iPhone student story decision:** keep `locopin(stu.)` Android-only for now; if iOS is needed later, ship a lightweight read-only PWA against `public.faculty_locations` rather than native SwiftUI.
- **Still pending (needs hardware/confirmation):** P1 item 6 (two-phone live loop test) and P1 item 7 (re-scan weak rooms + normalize stored room labels with explicit DB-write confirmation).
