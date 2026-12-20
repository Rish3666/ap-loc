# KNOCKIT & Integration Action Plan

Prioritized plan updated **2026-12-20**. Local `main` is synced with `origin/main` (`c3546e7`, clean working tree apart from untracked tooling `.agents/`); `knockit-v0.0.3` is published as a pre-release, and the `locate_room` RPC + offline fallback are implemented.

---

## P0 — Unblock `knockit-v0.0.3` & Schema Compatibility

- [x] **1. Sync local `main` with `origin/main` (`9ac105a`)** — synced; all subsequent commits pushed (`c3546e7`).
- [x] **2. Create permanent `KNOCKIT` release keystore** — keystore at `~/.config/knockit/knockit-release.jks`, gitignored `knockit/keystore.properties`, 4 GitHub Actions secrets configured, release signing wired in `knockit/app/build.gradle.kts`, and `.github/workflows/knockit-release.yml` decodes/cleans up the keystore and skips overwriting existing release assets.
- [x] **3. Align `KNOCKIT` with the evolved live `public.faculty_locations` schema** — `FacultyLocation` now models nullable `building`/`floor`/`room` plus `availability` and `note`; UI renders availability chips, notes, and `Location hidden` / `Offline`; tests cover nullable rows and availability/note parsing.
- [x] **4. Ship `knockit-v0.0.3`** — built with the permanent keystore, tagged `knockit-v0.0.3`, and published as pre-release `locopin v0.0.3` (rebranded `locopin(stu.)`, glide-up splash, updater fixes). One-time migration note: uninstall `v0.0.1`/`v0.0.2` once before installing `v0.0.3+`.

---

## P1 — `KNOCK` ↔ `KNOCKIT` End-to-End Integration & Accuracy

- [x] **5. Resolve `locate_room` RPC mismatch in `KNOCK`** — both paths shipped:
  - Deployed `public.locate_room(jsonb)` via [migration `20261220000005`](../supabase/migrations/20261220000005_locate_room_rpc.sql) (also reconciles `faculty_locations` schema/RLS).
  - Added offline `Cent-Med Cosine powed_e` `RoomLocalizer` fallback (`knock/lib/core/services/room_localizer.dart`, `knock/assets/room_model.json`) used when the RPC fails.
- [ ] **6. Test full live loop on 2 real Android phones**
  - Phone A (`locopin(prof.)`, signed in with `@woxsen.edu.in`) toggles **Sharing ON** inside a mapped Law-block room → verify `public.faculty_locations` row flips to `is_live = true` with `building`, `floor`, `room`, `confidence`, `availability`, `note`.
  - Phone B (`locopin(stu.)`) receives the change over WebSocket in `<1–2 s` with no pull-to-refresh.
  - Toggle **Pause** / **Sharing OFF** → verify student app updates cleanly to hidden/offline without crashing on `null` room.
- [ ] **7. Data quality pass (Law-block)**
  - Re-scan the 4 weak rooms listed in [DATABASE_AND_MODEL.md](./DATABASE_AND_MODEL.md) with 3–5 scans across `center` + `door`.
  - Normalize `Law-Block` → `Law-block`, `Computer lab` → `Computer Lab`, `Tutotial room 1` → `Tutorial room 1` (with explicit confirmation before DB write). *Read-side normalization is already applied in `export_model.py`, `locate_room`, and the offline model; raw DB rewrite pending.*
  - Re-run `scripts/export_model.py` and verify new LOSO accuracy beats `96/102 (94.1%)`.
  - Collect validation scans on a 2nd/3rd Android phone model to confirm cross-device `powed_e` invariance in the wild.

---

## P2 — Polish, Maintenance & Future

- [x] **8. Update root `README.md`** — reflects the 3-app architecture (`Campus Mapper`, `locopin(prof.)`, `locopin(stu.)`), shared Supabase backend, releases, and removes the outdated `web/` row.
- [x] **9. Add migration file** for the live `availability`, `note`, nullable columns, and owner RLS policies — covered by [supabase migration `20261220000005`](../supabase/migrations/20261220000005_locate_room_rpc.sql); `supabase/README.md` lists it.
- [x] **10. Clear minor deprecation warnings** — `Motion.kt` now uses `VibrationAttributes.USAGE_TOUCH` on API 33+ (deprecated `HAPTIC_FEEDBACK_ENABLED` read only pre-33); workflows upgraded to Node 24 action majors (`checkout@v7`, `setup-java@v6`, `setup-gradle@v6` with `cache-cleanup`, `upload-artifact@v7`).
- [x] **11. Decide iPhone student story** — **Decision:** keep `locopin(stu.)` Android-only for now; when iOS support is needed, ship a lightweight read-only PWA pointing at the same `public.faculty_locations` table (public `SELECT` RLS, publishable key, Realtime/periodic refresh). No native SwiftUI work scheduled.
