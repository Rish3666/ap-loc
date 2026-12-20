# Project State — Updated 2026-12-20

> Full documentation index: [`docs/README.md`](../docs/README.md) · Plan: [`docs/KNOCKIT_PLAN.md`](../docs/KNOCKIT_PLAN.md) · History: [`docs/WORK_LOG.md`](../docs/WORK_LOG.md)

## Current Position

- **Repository:** `https://github.com/Rish3666/ap-loc` (**PUBLIC**, `LICENSE.MD` = Proprietary — All Rights Reserved)
- **Local `main`:** `6ffcc7f` (`knockit-v0.0.2`) — **6 commits behind `origin/main` (`9ac105a`, `knock-v0.0.5`)**
- **Uncommitted local changes:** 5 modified files in `knockit/` (`+48 / -14`) queued for `knockit-v0.0.3` (splash/update-dialog layering fix, startup retry + `onResume` auto-install, `?per_page=100` + `15s` timeouts, OEM permission intent fallback)
- **Supabase (`mneisdmohpqxtxcajzgc`, `eu-west-1`):** Live & healthy (`public.survey_scans`, `public.access_points` view, 12-col `public.faculty_locations` with RLS + Realtime, `1` row present)

## Three Separate Apps

| App | Path | Latest Tag | Status |
| --- | --- | --- | --- |
| **Campus Mapper** | `mobile/` | `v0.0.5` | Complete; collecting Law-block scans into `survey_scans` |
| **KNOCK** (Professor) | `knock/` | `knock-v0.0.5` | Built by collaborator on `origin/main`; calls `locate_room` RPC *(missing in `public` routines — see P1 #5)* |
| **KNOCKIT** (Student) | `knockit/` | `knockit-v0.0.2` | Native Kotlin + Compose + Haze; needs permanent keystore + nullable `building`/`floor`/`room` + `availability`/`note` sync before `v0.0.3` |

## Immediate Next Actions

1. `git pull` / sync `origin/main` (`9ac105a`, `knock/**` only — zero conflict with `knockit/`).
2. Create permanent `~/.config/knockit/knockit-release.jks` + gitignored `knockit/keystore.properties` + GitHub Actions secrets + `signingConfigs.release` (see [`docs/RELEASE_AND_SIGNING.md`](../docs/RELEASE_AND_SIGNING.md)).
3. Update `KNOCKIT` `Models.kt` + UI for nullable `building`/`floor`/`room`, `availability`, and `note`.
4. Build, verify signature, commit, push, and publish **`knockit-v0.0.3`**.
5. Resolve `locate_room` RPC vs offline `room_model.json` (`Cent-Med Cosine powed_e`, **`96/102` = `94.1%` room / `101/102` = `99.0%` floor**) in `KNOCK`.
