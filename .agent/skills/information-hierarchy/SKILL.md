---
name: information-hierarchy
description: Load when building or reviewing the Home screen layout, visual ordering, and secondary navigation placement.
---

# Information Hierarchy Checklist

- [ ] Home top-to-bottom order is strictly:
  1. Large **Sharing location** toggle
  2. Detected **place** (dominant element)
  3. **Confidence** label + **Last scan** time + scan interval
  4. **Availability** segmented control (`Free` / `Busy` / `In class` / `Off duty`)
  5. One-line **note**
- [ ] Battery guide warning banner is visible only until battery guide checkboxes are complete.
- [ ] Secondary items (Settings, Battery Guide, Diagnostics) stay tucked behind clear secondary controls, never competing with the sharing toggle or detected place.
- [ ] Never display a room name unless `confidence == LocationConfidence.room`.
