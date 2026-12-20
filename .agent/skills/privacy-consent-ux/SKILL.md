---
name: privacy-consent-ux
description: Load when building or reviewing location sharing toggles, consent gating, pause controls, auto-off schedules, or data deletion.
---

# Privacy & Consent UX Checklist

- [ ] Sharing state (`On` / `Paused` / `Off`) is **always visible and unambiguous** via shape + text.
- [ ] Explicit consent checkbox is **unchecked by default** and **required** to finish onboarding.
- [ ] One-tap **Pause** sheet offers `30 min`, `1 hour`, and `Until tomorrow`.
- [ ] Auto-expiry / **Auto-off time** defaults to `6:00 PM` and is persisted locally.
- [ ] **What students see** preview card honestly mirrors what students actually see (never showing a room when confidence is below `room` or when paused/off-duty).
- [ ] **Delete my data** requires an explicit confirmation dialog before clearing mock/local state.
