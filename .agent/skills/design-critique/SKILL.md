---
name: design-critique
description: Load when performing a read-only design review comparing screens or screenshots against .agent/rules/design-system.md.
---

# Design Critique Checklist (Read-Only)

- [ ] Check strict monochrome compliance (`#000 #fff #111 #333 #666 #999 #e5e5e5 #f5f5f5` only; zero accents, gradients, or shadows).
- [ ] Check typography (`12/14/16/20/28`, weights `400/600`, system font only) and `8px` spacing grid.
- [ ] Check `1px` borders, `12px` radius, `>= 48px` tap targets, and `120ms` opacity/press motion only.
- [ ] Check skeleton loading (no spinners) and shape+text status dots (`●`, `○`, `◌`).
- [ ] Return a **ranked list**: `Severity (P0-P3) | Screen | Problem | Exact Fix | Owner Folder`. Never edit code.
