# KNOCKIT & Integration Action Plan

Prioritized plan starting from the exact state on **2026-12-20** (local `main` at `6ffcc7f`, `origin/main` at `9ac105a` with `KNOCK v0.0.5`, 5 uncommitted `knockit/` edits on disk).

---

## P0 — Unblock `knockit-v0.0.3` & Schema Compatibility

- [ ] **1. Sync local `main` with `origin/main` (`9ac105a`)**
  - Pull/rebase the 6 new collaborator `KNOCK` commits (`knock/**` only — zero overlap with `knockit/`).
  - Keep existing uncommitted `knockit/` edits safe (`git stash` or commit after signing fix).
- [ ] **2. Create permanent `KNOCKIT` release keystore** *(fixes `"App not installed as package conflicts with an existing package."` permanently)*
  - Exact commands are in [RELEASE_AND_SIGNING.md](./RELEASE_AND_SIGNING.md).
  - Store `.jks` outside git (`~/.config/knockit/knockit-release.jks`), credentials in gitignored `knockit/keystore.properties`, and upload the 4 secrets (`KNOCKIT_KEYSTORE_BASE64`, `KNOCKIT_KEYSTORE_PASSWORD`, `KNOCKIT_KEY_ALIAS`, `KNOCKIT_KEY_PASSWORD`) to GitHub Actions.
  - Wire `signingConfigs.create("release")` in `knockit/app/build.gradle.kts`.
  - Update `.github/workflows/knockit-release.yml` to decode the keystore from secrets, clean it up in `if: always()`, and stop blindly `--clobber`ing an already-uploaded release APK with mismatched signatures.
- [ ] **3. Align `KNOCKIT` with the evolved live `public.faculty_locations` schema**
  - Live table now has **nullable** `building`, `floor`, `room` (`null` when professor stops/pauses sharing) plus **`availability`** and **`note`** columns written by `KNOCK`.
  - Update `knockit/app/src/main/java/app/knockit/data/Models.kt` (`building: String?`, `floor: String?`, `room: String?`, `availability: String?`, `note: String?`), `SupabaseRealtimeClient.kt`, and `FacultyRepository.kt`.
  - Update `FacultyCard.kt` and `FacultyDetailSheet.kt` to render `availability` badge/chip, optional `note`, and graceful `"Location hidden"` / `"Offline"` state when `room == null` or `isLive == false`.
  - Add JUnit test cases in `SupabaseParsingTest.kt` for nullable `building`/`floor`/`room` + `availability` + `note`.
- [ ] **4. Ship `knockit-v0.0.3`**
  - Includes the 5 already-staged fixes on disk:
    - `KnockitRoot.kt`: show `UpdateAvailableDialog` *after* splash dissolves (`splashDone && state.showUpdateDialog`).
    - `AppViewModel.kt`: 1 retry after `2s` on startup check error + auto-launch `installApk` in `onResume()` after granting Unknown Apps + 30s retry.
    - `UpdateChecker.kt`: `?per_page=100` + `15s` timeouts + explicit redirects.
    - `UpdateInstaller.kt`: explicit redirects + `Uri.fromParts("package", ...)` + OEM fallback intent.
    - `build.gradle.kts`: `versionCode = 3`, `versionName = "0.0.3"`.
  - Build with permanent keystore (`./gradlew testDebugUnitTest assembleRelease --no-daemon`), verify cert is **not** `CN=Android Debug`, commit, push, tag `knockit-v0.0.3`, and publish release.
  - **One-time migration note:** Uninstall old `v0.0.1`/`v0.0.2` once on phone before installing `v0.0.3`; every update after `v0.0.3` installs cleanly in-place.

---

## P1 — `KNOCK` ↔ `KNOCKIT` End-to-End Integration & Accuracy

- [ ] **5. Resolve `locate_room` RPC mismatch in `KNOCK`**
  - `knock/lib/core/services/supabase_tracking_service.dart` calls `_client.rpc('locate_room', ...)`, but live `public` schema currently only has routine `set_faculty_locations_updated_at`.
  - Choose one:
    - **(Recommended)** Port offline **`Cent-Med Cosine powed_e`** (`mobile/assets/room_model.json` + `mobile/lib/services/room_localizer.dart`, verified **`94.1%` room / `99.0%` floor**) into `KNOCK` — instant offline predictions, zero RPC latency.
    - **Or** deploy a `public.locate_room` Postgres RPC implementing `Cent-Med Cosine powed_e` directly on `survey_scans`.
- [ ] **6. Test full live loop on 2 real Android phones**
  - Phone A (`KNOCK`, signed in with `@woxsen.edu.in`) toggles **Sharing ON** inside a mapped Law-block room → verify `public.faculty_locations` row flips to `is_live = true` with `building`, `floor`, `room`, `confidence`, `availability`, `note`.
  - Phone B (`KNOCKIT`) receives the change over WebSocket in `<1–2 s` with no pull-to-refresh.
  - Toggle **Pause** / **Sharing OFF** → verify `KNOCKIT` updates cleanly to hidden/offline without crashing on `null` room.
- [ ] **7. Data quality pass (Law-block)**
  - Re-scan the 4 weak rooms listed in [DATABASE_AND_MODEL.md](./DATABASE_AND_MODEL.md) with 3–5 scans across `center` + `door`.
  - Normalize `Law-Block` → `Law-block`, `Computer lab` → `Computer Lab`, `Tutotial room 1` → `Tutorial room 1` (with explicit confirmation before DB write).
  - Re-run `scripts/export_model.py` and verify new LOSO accuracy beats `96/102 (94.1%)`.
  - Collect validation scans on a 2nd/3rd Android phone model to confirm cross-device `powed_e` invariance in the wild.

---

## P2 — Polish, Maintenance & Future

- [ ] **8. Update root `README.md`** to reflect the 3-app architecture (`Campus Mapper`, `KNOCK`, `KNOCKIT`) and remove outdated `web/` placeholder row.
- [ ] **9. Add `knockit/supabase` migration file** for the live `availability`, `note`, nullable columns, and owner RLS policies so repo migrations match production schema 1:1.
- [ ] **10. Clear minor deprecation warnings** (`HAPTIC_FEEDBACK_ENABLED` in `Motion.kt:315`, Node 20 GitHub Actions warnings in `.github/workflows/*.yml`).
- [ ] **11. Decide iPhone student story** (lightweight read-only PWA pointing to the same `public.faculty_locations` table, or native SwiftUI later — `KNOCKIT` Kotlin is Android-only).
