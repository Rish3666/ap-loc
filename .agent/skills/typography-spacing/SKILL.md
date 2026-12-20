---
name: typography-spacing
description: Load when laying out text styles, headings, rows, cards, or verifying 1.3x font scaling and the 8px grid.
---

# Typography & Spacing Checklist

- [ ] System font only (no `google_fonts`, no custom font families).
- [ ] Font sizes strictly from `{12, 14, 16, 20, 28}`; font weights strictly `{400, 600}`.
- [ ] Spacing and padding strictly follow the `8px` grid (`8`, `16`, `24`, `32`).
- [ ] Layouts survive `1.3x` text scale with **zero overflow**: use `Flexible`, `Expanded`, `Wrap`, and `ConstrainedBox(minHeight: ...)` — never fixed heights on containers holding text.
- [ ] Long professor names and long room/building labels wrap or ellipsize cleanly without clipping adjacent controls.
