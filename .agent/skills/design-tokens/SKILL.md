---
name: design-tokens
description: Load when creating or reviewing theme files, colors, typography, spacing, borders, or radii in mobile/lib/core/theme or feature widgets.
---

# Design Tokens Checklist

- [ ] One canonical theme source in `mobile/lib/core/theme/` exposing light and dark `ThemeData` plus typed token classes (`BwColors`, `BwSpace`, `BwRadius`, `BwType`, `BwBorder`, `BwMotion`).
- [ ] Only the 8 monochrome hex values exist (`#000000`, `#FFFFFF`, `#111111`, `#333333`, `#666666`, `#999999`, `#E5E5E5`, `#F5F5F5`).
- [ ] Zero hardcoded `Color(0x...)`, `Colors.*` (outside core), font sizes, radii, borders, or raw spacing ints inside `lib/features/`.
- [ ] Elevation and shadows are explicitly `0` / empty across buttons, cards, sheets, app bars, and navigation chrome.
- [ ] Light and dark themes invert the palette cleanly using `ThemeMode.system`.
