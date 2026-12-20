---
name: handoff-spec
description: Load when writing or updating mobile/README.md for developer handoff.
---

# Handoff Spec Checklist

- [ ] Include **How to run** commands (`flutter pub get`, `flutter analyze`, `flutter test`, `flutter run`, emulator & phone notes).
- [ ] Include a clear **Folder map** (`lib/core`, `lib/features/*`, `test/`).
- [ ] Document **Design tokens** (palette, type scale, spacing grid, radii, borders, status shapes, motion).
- [ ] Document every **Screen state** (`loading`, `empty`, `error`, `offline`, `stale`, `paused`, `off-duty`).
- [ ] List exact **TODO hooks & provider overrides** for plugging in the real `ScanService`, `PermissionService`, `ConfigService`, and `ProfessorRepository` API.
