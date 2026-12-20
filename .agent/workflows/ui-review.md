# Workflow: `/ui-review`

Run a read-only quality review across every professor-app screen and state before Phase 3 fixes and final handoff.

## Inputs
- Target viewport: `360x800` (and small phone / landscape sanity check)
- Themes: **Light** and **Dark** (inverted monochrome palette)
- Font scales: **`1.0x`** and **`1.3x`**
- Screens to cover:
  1. Onboarding (page 1: what is shared, page 2: consent gating, page 3: permission explainer + denied/permanently denied)
  2. Home (live room, floor-only, block-only, uncertain/unknown, stale > 15 min, sharing paused, off-duty, loading skeleton, error, offline, long names/labels, battery banner visible & hidden)
  3. Settings (pause sheet, auto-off time, scan interval, what students see preview, delete data confirmation, sign out)
  4. Battery Guide (all 5 OEM cards, checkboxes unchecked & checked)
  5. Diagnostics (loading skeleton, empty, populated last 10 scans, error)

## Steps
1. Capture screenshots of every screen and state above at `360x800`, light and dark, at `1.0x` and `1.3x` font scale (note clearly if Flutter/emulator is unavailable in this environment and substitute static code audit).
2. Run three **read-only** reviewers in parallel:
   - **`accessibility-review`** over every screen and control.
   - **`design-critique`** comparing every screen/screenshot against `.agent/rules/design-system.md`.
   - **`ux-microcopy`** over every visible user-facing string.
3. Merge all findings into **one ranked fix list** sorted by severity (`P0` blocker → `P1` high → `P2` medium → `P3` polish), with columns:
   - Severity
   - Screen / State
   - Problem
   - Exact Fix
   - Owner Folder
4. Do **not** edit code during `/ui-review`. Reassign each fix back to its owner folder agent, then run one repeat pass of Step 2 on the updated result.
