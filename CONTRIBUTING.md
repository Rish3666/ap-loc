# Contributing to `ap-loc`

Thank you for your interest in **ap-loc** (**Campus Mapper**, **PinHere**, and **PinWhere**).

> **License notice:** This repository is **Proprietary — All Rights Reserved** (see [`LICENSE.MD`](./LICENSE.MD)). Source visibility on GitHub does **not** grant permission to copy, modify, redistribute, or use this software without prior written permission from the copyright holders (**Farhan Ansari** and **Rishvarma**). Only authorized collaborators may contribute or deploy builds.

## Repository Layout

| Directory | App | Stack | Release Tag |
| --- | --- | --- | --- |
| `mobile/` | **Campus Mapper** (Wi-Fi survey logger) | Flutter (Dart) | `v0.0.x` |
| `knock/` | **PinHere** (Professor app) | Flutter (Dart) | `knock-v*` |
| `knockit/` | **PinWhere** (Student app) | Kotlin + Jetpack Compose + Haze | `knockit-v*` |
| `supabase/` | Shared Postgres schema, RLS, Realtime, `locate_room` RPC | SQL migrations | — |
| `scripts/` | Offline model exporter (`export_model.py`) | Python 3 | — |
| `docs/` | Architecture, database/model spec, release runbook | Markdown | — |

## Workflow

1. **Sync before editing:** Fetch and pull the latest `main` (`git fetch origin`).
2. **Branch per change:** Create a focused branch (e.g., `fix/floor-pill-contrast` or `feat/availability-note`) and open a Pull Request against `main`.
3. **Follow Conventional Commits:**
   - `feat(knockit): ...` / `fix(knock): ...` / `feat(db): ...` / `test(mobile): ...` / `docs: ...` / `chore: ...`
4. **Never break release signing:**
   - Keep `applicationId` / package IDs unchanged so existing installs update cleanly in-place.
   - Always use the shared permanent release keystore configured via GitHub Actions Secrets — never rotate keys casually or publish mismatched debug builds.
   - Bump `versionCode` / build number (`+N`) strictly upward on every release.

## Local Checks Before Opening a PR

### Flutter (`mobile/` or `knock/`)
```bash
cd mobile   # or cd knock
flutter pub get
flutter analyze
flutter test
```

### Android Kotlin (`knockit/`)
```bash
cd knockit
./gradlew testDebugUnitTest assembleRelease --no-daemon
```

### Database (`supabase/`)
- Never run unreviewed destructive SQL against the production Supabase project.
- Add forward-only, idempotent SQL migrations under `supabase/migrations/`.
- Keep RLS enabled on all public tables: public read only where intended (`faculty_locations`), owner-scoped authenticated writes, and `REVOKE ALL FROM PUBLIC` on `SECURITY DEFINER` RPCs.

## Hard Rules (Never Commit)

- Raw campus Wi-Fi CSV dumps or survey exports (only `data/sample_schema.csv` is tracked)
- `.env` / `.env.local` files or secret keys (`service_role`, `sb_secret_`, JWTs)
- Signing keystores or credential files (`*.jks`, `*.keystore`, `key.properties`, `keystore.properties`, `local.properties`)
- Personal data (emails, phone numbers, real-time professor location snapshots)
- Build artifacts (`build/`, `.dart_tool/`, `.kotlin/`, `*.apk`)

## Code of Conduct

Please follow [`CODE_OF_CONDUCT.md`](./CODE_OF_CONDUCT.md) in all issues, pull requests, and reviews.
