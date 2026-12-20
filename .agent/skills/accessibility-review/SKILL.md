---
name: accessibility-review
description: Load when building or auditing semantics, contrast, tap target sizes, focus order, and 1.3x font scaling across screens.
---

# Accessibility Review Checklist

- [ ] Every interactive control (`BwButton`, `BwToggle`, `BwSegmented`, `BwRow`, checkboxes, navigation buttons) exposes clear `Semantics` labels, roles, and selected/checked/toggled states.
- [ ] Contrast meets WCAG **AA** (>= 4.5:1 normal text, >= 3:1 large text/controls) in both light and dark inverted palettes (avoid `#999999` text on `#FFFFFF` or `#666666` text on `#000000` for body copy!).
- [ ] Every tap target is at least `48x48` logical pixels.
- [ ] Logical top-to-bottom focus/reading order matching visual hierarchy.
- [ ] Zero `RenderFlex` overflow or clipped labels at `1.3x` font scale.
- [ ] Status is never conveyed by color alone (always shape + text).
