# Campus Professor Locator (`ap-loc`) — Documentation Index

Last updated: **2026-12-20**

`ap-loc` is a multi-floor indoor professor locator built on existing campus Wi-Fi BSSID/RSSI signals (no extra hardware), organized as **three separate Android apps** sharing a single Supabase backend (`pro loc tra`, ref `mneisdmohpqxtxcajzgc`, `eu-west-1`, Postgres 17).

## Documentation Map

| File | What it covers |
| --- | --- |
| [WORK_LOG.md](./WORK_LOG.md) | Chronological record of all completed work, commits, releases, benchmarks, pivots, and pending local edits |
| [DATABASE_AND_MODEL.md](./DATABASE_AND_MODEL.md) | Live Supabase schema (`survey_scans`, `access_points`, `faculty_locations`), RLS policies, `Cent-Med Cosine powed_e` algorithm, LOSO benchmark, and re-scan priorities |
| [KNOCKIT_PLAN.md](./KNOCKIT_PLAN.md) | Prioritized roadmap, live bugs/schema gaps discovered, and step-by-step execution plan for `KNOCKIT v0.0.3+` and `KNOCK` ↔ `KNOCKIT` integration |
| [RELEASE_AND_SIGNING.md](./RELEASE_AND_SIGNING.md) | Tag namespaces, release runbook, permanent Android keystore setup (fixing signature conflicts), and device testing guide |

Related existing project docs:
- [Root README](../README.md) · [LICENSE.MD](../LICENSE.MD) *(Proprietary — All Rights Reserved)*
- [KNOCK README](../knock/README.md) · [Supabase README](../supabase/README.md) · [Data README](../data/README.md)
- Phase 1 planning archive: [PROJECT.md](../.planning/PROJECT.md) · [SPEC.md](../.planning/SPEC.md) · [UI-SPEC.md](../.planning/UI-SPEC.md) · [ROADMAP.md](../.planning/ROADMAP.md) · [STATE.md](../.planning/STATE.md)

## Three-App Architecture

```mermaid
flowchart LR
    M["Campus Mapper (mobile/)\nFlutter · v0.0.5\nSurvey & CSV Logger"] -->|INSERT scans| SS["public.survey_scans\n(Supabase Postgres 17)"]
    SS -->|live SQL view| AP["public.access_points"]
    SS -->|scripts/export_model.py| RM["room_model.json\n(18.1 KiB, powed_e)"]
    RM -.->|offline fallback| K["locopin(prof.) (knock/)\nFlutter · knock-v0.0.5\nProfessor App"]
    K -->|locate_room RPC| SS
    K -->|authenticated UPSERT| FL["public.faculty_locations\n(RLS + Realtime)"]
    FL -->|Phoenix WebSocket\npostgres_changes| KI["locopin(stu.) (knockit/)\nKotlin + Compose · v0.0.3\nStudent App"]
```

| App | Directory | Stack | Release Tag | Latest Release | Role |
| --- | --- | --- | --- | --- | --- |
| **Campus Mapper** | `mobile/` | Flutter (Dart) | `v0.0.x` | `v0.0.5` | Field Wi-Fi survey logger → `survey_scans` (plus direct `access_points` lookup) |
| **locopin(prof.)** | `knock/` | Flutter (Dart) | `knock-v*` | `knock-v0.0.5` | Professor app (Auth, sharing toggle, pause, availability, note, room tracking via RPC + offline fallback) |
| **locopin(stu.)** | `knockit/` | Kotlin + Jetpack Compose + Haze | `knockit-v*` | `knockit-v0.0.3` | Student app (liquid-glass UI, live Realtime feed, floor explorer, auto-updater) |

> **Current repo state (2026-12-20):** Local `main` is synced with `origin/main` (`c3546e7`), working tree clean apart from untracked `.agents/`. `knockit-v0.0.3`, the `locate_room` RPC, and the offline `RoomLocalizer` fallback are shipped. Remaining items in [KNOCKIT_PLAN.md](./KNOCKIT_PLAN.md) need physical Android phones / a confirmed DB data-quality write.
