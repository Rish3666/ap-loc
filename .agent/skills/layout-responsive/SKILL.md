---
name: layout-responsive
description: Load when building or auditing responsive layouts across 360x800, small phones, and landscape viewports.
---

# Responsive Layout Checklist

- [ ] Every screen wraps content cleanly in `SafeArea` respecting notches, gesture bars, and landscape cutouts.
- [ ] Screen bodies scroll vertically (`SingleChildScrollView` or `ListView`) so small phones and landscape never overflow.
- [ ] Content constrains cleanly on wider screens (centered readable column) without awkward stretched toggles or rows.
- [ ] Bottom sheets scroll cleanly when the screen height is short (e.g., landscape or `1.3x` font scale).
- [ ] Check at `360x800`, compact phone (`320x640`), and landscape (`800x360`).
