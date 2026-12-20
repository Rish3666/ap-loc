---
trigger: always_on
---

# Mobile Scope Rule

- **Allowed paths:** edit only `/mobile` and `/.agent`. Never touch `/backend`, `/web`, `/data`, or `/.github`.
- **Folder ownership:** each swarm agent edits only the single folder it owns. Never edit another agent's folder.
- **Frozen core:** `lib/core/` is frozen after Phase 0. If a feature needs a core change, record it in your final report instead of editing `lib/core/`.
- **Build & dependencies:** do not modify CI workflows, `compileSdk`, or deliberately pinned dependency versions. Only `flutter_riverpod`, `shared_preferences`, and `flutter_lints` are permitted (added only if missing).
- **State management:** Riverpod only (`Provider`, `FutureProvider`, `StreamProvider`, `Notifier`, `NotifierProvider`, `AsyncNotifier`, `AsyncNotifierProvider`). No `StateProvider`, no `StateNotifier`, no code generators.
- **No prohibited packages:** no `google_fonts`, no animation libraries, no icon packs, no network/auth/Wi-Fi runtime calls in this UI phase.
- **Mock-only scope:** real Wi-Fi scanning, foreground service, auth, and backend networking are out of scope. Leave clearly marked `// TODO:` hooks at service boundaries.
- **Privacy / honesty invariant:** **never display a room name unless `confidence == LocationConfidence.room`**.
- **Git safety:** do not run `git commit`, `git push`, create branches or PRs, or deploy/host anything. Keep all changes local in the working tree.
