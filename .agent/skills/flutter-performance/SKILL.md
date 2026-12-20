---
name: flutter-performance
description: Load when optimizing Flutter widget rebuilds, lists, const usage, or checking package footprint.
---

# Flutter Performance Checklist

- [ ] Use `const` constructors on widgets, paddings, edges, and styles wherever possible.
- [ ] Scope `ref.watch` tightly (or use `.select(...)`) so unrelated sections don't rebuild when a single field changes.
- [ ] Use lazy `ListView.builder` / `ListView.separated` for scrollable lists (e.g., Diagnostics scans, Battery Guide OEM cards).
- [ ] Dispose `TextEditingController`, `PageController`, `FocusNode`, and stream subscriptions cleanly.
- [ ] Zero heavy packages (no animation libraries, no icon packs, no `google_fonts`, no code generators).
