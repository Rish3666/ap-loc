---
name: golden-and-widget-tests
description: Load when writing Flutter widget tests or golden screenshot tests under mobile/test/.
---

# Golden & Widget Tests Checklist

- [ ] Override Riverpod providers cleanly with mock services/data inside `ProviderScope(overrides: [...])` so tests are 100% deterministic.
- [ ] Test every critical state: Home (`live room`, `floor-only`, `block-only`, `uncertain/unknown`, `stale`, `paused`, `off-duty`, `loading`, `error`, `offline`, `long labels`).
- [ ] Test Onboarding consent gating (`Continue` disabled until checkbox checked) and permission states (`granted`, `denied`, `permanentlyDenied`).
- [ ] Test `describeLocation`: **never** outputs a room name unless `confidence == LocationConfidence.room`.
- [ ] Golden tests cover Light & Dark themes at `360x800` and `1.3x` font scale (with note that golden baselines must be generated via `flutter test --update-goldens` when Flutter SDK is installed).
