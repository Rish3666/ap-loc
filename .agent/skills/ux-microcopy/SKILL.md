---
name: ux-microcopy
description: Load when writing or reviewing any user-facing label, heading, empty state, error message, or privacy explanation.
---

# UX Microcopy Checklist

- [ ] Short, plain, honest language written for university professors — **zero technical jargon** (no "BSSID", "RSSI", "foreground service", "API", "RLS" on main user screens; Diagnostics may show technical AP fields cleanly).
- [ ] Honest uncertainty: show `"Location uncertain"` instead of guessing when confidence is unknown.
- [ ] Never expose a room label when `confidence != room` (show `"Floor X · Block"` or `"Block"` or `"Location uncertain"`).
- [ ] Every error states **what happened** and **what to do next** in one or two short sentences.
- [ ] Confirm destructive actions (`Delete my data`) with explicit, calm wording describing what will be erased.
