# Roadmap: Campus Mapper (`ap-loc`)

## Overview

`ap-loc` delivers multi-floor indoor positioning using existing campus Wi-Fi infrastructure with zero extra hardware. Phase 1 ships the offline-first Android **Mapper Mode** CSV logger in pure Flutter (Dart) with a strict dark-mode, zero-jargon UI so clean ground-truth scans can be collected right away. Phase 2 builds on that real CSV dataset with **Live Track** positioning (Strongest-AP baseline + k-NN), the backend localization API (`backend/`), and the student web dashboard (`web/`).

## Phases

**Phase Numbering:**
- Integer phases (1, 2): Planned milestone work
- Decimal phases (1.1, 2.1): Urgent insertions (marked with INSERTED)

- [ ] **Phase 1: Mapper Mode (Android CSV Logger)** - Dart-only Flutter app that captures fresh, uncached, `scan_id`-grouped Wi-Fi scans into local CSV with strict dark-mode zero-jargon UX and a clean `Live` tab placeholder.
- [ ] **Phase 2: Live Track + Backend API + Web Dashboard** - Real-time localization (Strongest-AP + optional k-NN), `backend/` API (FastAPI or Rust Axum), and `web/` student dashboard consuming the Phase 1 CSV dataset.

## Phase Details

### Phase 1: Mapper Mode (Android CSV Logger)
**Goal**: Field mappers can reliably log fresh, labeled multi-AP Wi-Fi scans on Android to an app-private CSV and export them via share sheet—using Dart-only Flutter code and an ultra-clean dark UI.
**Depends on**: Nothing (first phase)
**Requirements**: `P1-01`, `P1-02`, `P1-03`, `P1-04`, `P1-05`, `P1-06`, `P1-07`
**Success Criteria** (what must be TRUE):
  1. App runs strictly in dark mode (`#0F1115` canvas, zero light mode/toggle) with zero jargon and zero custom Kotlin/Java application code.
  2. Missing Precise Location permission or disabled system Location toggle shows an inline dark fix banner with action button and blocks `Scan`.
  3. Every tap of `Scan` triggers a real fresh `WiFiScan.instance` scan (never silent stale cache), handles Android 4 scans / 2 min throttling with live countdown + `Developer Options -> Wi-Fi scan throttling`, and supports `1x`/`3x` bursts.
  4. All detected APs per scan are appended to app-private CSV with exact 11-column header (`scan_id,timestamp_ms,device_model,building,floor,room,spot,ssid,bssid,rssi_dbm,freq_mhz`), persisted across restarts, undoable by last `scan_id`, and exportable via Android share sheet.
  5. Post-scan readout shows saved AP count + strongest 5 GHz BSSID prefix & dBm (or strongest band fallback), recent APs render via `ListView.builder`, and `Live` tab is a clean minimal placeholder.
**Plans**: 3 plans (suggested wave breakdown)

Plans:
- [ ] 01-01: Domain models, RFC 4180 CSV repository (atomic append, header init, `Undo` last `scan_id`, export path), and sticky label preferences (`Building`, `Floor`) + unit tests.
- [ ] 01-02: Permission & Location toggle guard service + fresh `WiFiScan.instance` pipeline with timeout, `1x`/`3x` burst runner, and Android 4/2min throttle cooldown tracker + unit tests.
- [ ] 01-03: Strict dark-mode Material 3 theme (`UI-SPEC.md`), 2-tab shell (`Map` / `Live` placeholder), zero-jargon `Map` screen with thumb-zone `Scan` dock and `ListView.builder` preview + widget tests.

### Phase 2: Live Track + Backend API + Web Dashboard
**Goal**: Turn collected Phase 1 CSV fingerprint maps into live indoor floor/room predictions in the mobile `Live` tab, backed by an API service and student web view.
**Depends on**: Phase 1 (requires validated Phase 1 CSV schema and real campus survey scans)
**Requirements**: TBD (scoped after Phase 1 field survey data is reviewed)
**Success Criteria** (what must be TRUE):
  1. `backend/` exposes localization endpoints ingesting the exact Phase 1 11-column CSV schema (`scan_id`-grouped Strongest-AP baseline and k-NN matching).
  2. Mobile `Live` tab queries/matches live fresh scans and displays predicted `Building`, `Floor`, and `Room` cleanly in the same dark-mode, zero-jargon design language.
  3. `web/` provides a lightweight student web dashboard for inspecting mapped coverage and live/predicted locations.
**Plans**: TBD

Plans:
- [ ] 02-01: Offline evaluation script & localization engine (Strongest-AP baseline vs weighted k-NN) validated on real Phase 1 CSV data.
- [ ] 02-02: `backend/` API service (FastAPI or Rust Axum) serving map ingest and predict endpoints.
- [ ] 02-03: Mobile `Live` tab integration + `web/` student dashboard.

## Progress

**Execution Order:**
Phases execute in numeric order: 1 → 2

| Phase | Plans Complete | Status | Completed |
|-------|----------------|--------|-----------|
| 1. Mapper Mode (Android CSV Logger) | 0/3 | Ready to plan | - |
| 2. Live Track + Backend API + Web Dashboard | 0/TBD | Not started | - |
