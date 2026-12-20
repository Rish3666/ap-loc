---
name: state-design
description: Load when implementing or reviewing screen states including loading, empty, error, offline, stale, paused, and off-duty.
---

# State Design Checklist

- [ ] Every screen explicitly handles:
  - **Loading** (monochrome **Skeleton**, never a spinner)
  - **Empty** (`EmptyState` with clear next step)
  - **Error** (what happened + what to do + Retry button)
  - **Offline** (plain offline indicator + last known time)
  - **Stale** (> 15 min: hollow dot `○` + honest age label)
  - **Paused** (sharing paused banner + resume action)
  - **Off duty** (clear off-duty state where students see you unavailable)
- [ ] Transitions between states use at most `120ms` opacity/press feedback.
- [ ] State changes are deterministic and testable through Riverpod provider overrides.
