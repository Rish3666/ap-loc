---
name: flutter-widget-architecture
description: Load when structuring feature folders, Riverpod providers, service interfaces, mock implementations, and reusable widgets.
---

# Flutter Widget Architecture Checklist

- [ ] Feature-first layout under `lib/features/<feature>/` (`onboarding`, `home`, `settings`, `battery_guide`, `diagnostics`).
- [ ] Shared theme, models, services, providers, helpers, and primitives live in `lib/core/` (frozen after Phase 0).
- [ ] Small, composable `const` widgets; avoid monolithic `build()` methods.
- [ ] UI depends only on abstract interfaces (`ProfessorRepository`, `ScanService`, `PermissionService`, `ConfigService`) via Riverpod providers.
- [ ] Swapping mock implementations for real services requires only **one `ProviderScope(overrides: [...])` block**.
