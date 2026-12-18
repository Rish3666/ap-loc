---
phase: "1"
slug: "mapper-mode"
status: approved
shadcn_initialized: false
preset: none
created: "2026-12-19"
---

# Phase 1: Mapper Mode — UI Design Contract

> Visual, interaction, contrast, copy, and layout contract for the Android-first Flutter (Dart) `Campus Mapper` app. Strict dark mode only. Zero-jargon utility aesthetic.

---

## Mobile Design CHECKPOINT

*(Completed per `.agents/skills/mobile-design/SKILL.md` after reading `mobile-design-thinking.md`, `touch-psychology.md`, `mobile-color-system.md`, `platform-android.md`, and `mobile-performance.md`, and querying `ui-ux-pro-max`.)*

```text
CHECKPOINT:

Platform:   Android-first (Material 3 dark foundation, edge-to-edge SafeArea, system back gesture safe)
Framework:  Flutter (Dart) — zero custom Kotlin/Java application code
Files Read: mobile-design/SKILL.md, mobile-design-thinking.md, touch-psychology.md,
            mobile-color-system.md, platform-android.md, mobile-performance.md,
            ui-ux-pro-max/SKILL.md (+ search.py: design-system, ux contrast, flutter stack)

3 Principles I Will Apply:
1. Thumb-Zone Fitts' Law: Anchor the single unmistakable primary `Scan` CTA (56dp height) at the bottom
   within easy one-handed thumb arc above the 2-tab bar; every interactive control >= 48dp hit target
   with >= 8–12dp spacing.
2. Targeted Rebuilds & Virtualized Lists: Use `ListView.builder` with fixed `itemExtent: 56` and `const`
   leaf widgets for the recent AP list; scope timer/scan state updates to small builders so cooldown
   ticks never rebuild inputs or the whole screen.
3. Calm OLED-Safe Dark Contrast: Force `ThemeMode.dark` (`#0F1115` canvas, `#181B22` surface, 1px `#2A2F3A`
   hairlines, zero heavy shadows). Pair semantic colors (emerald/amber/coral, all >=6.3:1 on surface)
   with icons and monospace text so color is never the sole indicator.

Anti-Patterns I Will Avoid:
1. ScrollView / ListView(children: ...) for AP scans -> ListView.builder with fixed itemExtent.
2. Tech jargon, decorative stat cards, marketing copy, or light/dark toggle -> Minimal chrome, plain labels.
3. Touch targets < 48dp or hidden gesture-only actions -> Visible labeled buttons with Material ripple + haptics.
```

### Component Decomposition (Map Screen)

- **PRIMARY ACTION:** `Scan` button — anchored at the bottom thumb zone (56dp height, full available width beside compact `1x`/`3x` segmented toggle).
- **TOUCH TARGETS:**
  - `Scan` button: `56dp` height, expanded width (≥160dp)
  - `1x`/`3x` toggle: `48dp` height, `≥96dp` total width (`48dp` per segment)
  - `Undo` / `Export` actions: `48dp` × `≥72dp` hit area each
  - `Spot` chips (`center` / `door` / `corner`): `48dp` min touch height (visual chip 36dp padded to 48dp tap area via `MaterialTapTargetSize.padded`)
  - Bottom tabs (`Map`, `Live`): `64–72dp` bar height, half-width each (`≥180dp` × `64dp`)
  - Gaps: `8dp` tight / `12dp` control group / `16dp` section edge
- **SCROLLABLE CONTENT:** Recent scan AP preview list — `ListView.builder`, `itemExtent: 56`, typical 10–120 APs/scan, smooth 60fps.
- **STATE REQUIREMENTS:** Scoped `ChangeNotifier` / `ValueNotifier` controllers separated into service layer (permissions, Wi-Fi scan gateway, CSV repository, persisted location label preferences). No business logic inside widgets.
- **PLATFORM DIFFERENCES:** Android Material 3 ripple (`InkWell`/`FilledButton`), Android back gesture safe (no hijacked back), Android Share Sheet (`share_plus`), `HapticFeedback.lightImpact` on toggle/chip, `mediumImpact` on scan start, `heavyImpact` / selection click on saved result.
- **OFFLINE CONSIDERATION:** 100% offline-first. No network calls in Phase 1.

### UI-UX-Pro-Max Synthesis

- Verified via `python3 .agents/skills/ui-ux-pro-max/scripts/search.py`:
  - Design dials aligned with user mandate: **Variance 2/10** (minimal, disciplined), **Motion 2/10** (subtle 100–200ms GPU-friendly transitions, respect reduced motion), **Density 8/10** (compact factual telemetry rows).
  - Stack guidance confirmed: `Theme.of(context)` token access, `darkTheme` in `MaterialApp` (here strictly `ThemeMode.dark` per user hard mandate — no light mode), `ListView.builder` for AP lists.
  - Contrast guidance confirmed: minimum 4.5:1 normal text contrast measured directly against dark surfaces (not assumed from light mode).

---

## Design System

| Property | Value |
|----------|-------|
| Framework | Flutter (Dart) — Material 3 (`useMaterial3: true`) |
| Theme Mode | `ThemeMode.dark` (forced; **NO light theme, NO toggle**) |
| Component library | Built-in Flutter Material 3 widgets |
| Icon library | Material Icons (`Icons.*_outlined` inactive / `Icons.*` active, vector only, zero emojis) |
| Primary Font | `Roboto` (Android system sans-serif, `sp` scaling) |
| Monospace Font | `Roboto Mono` / platform monospace fallback (`fontFamily: 'monospace'`, `FontFeature.tabularFigures()`) |
| Elevation Style | Flat dark surfaces + 1px `#2A2F3A` hairline borders (avoid heavy drop shadows) |

---

## Color (Strict Dark Mode — WCAG Verified)

All contrast ratios computed via WCAG 2.1 relative luminance formula against Canvas (`#0F1115`) and Surface (`#181B22`).

| Token | Hex | Role / Usage | Contrast vs `#0F1115` | Contrast vs `#181B22` | Rating |
|-------|-----|--------------|-----------------------|-----------------------|--------|
| `canvas` | `#0F1115` | 60% — App background, SafeArea scaffold, splash background | — | — | — |
| `surface` | `#181B22` | 30% — Inputs, bottom action dock, tab bar, AP row container, banners | 1.10:1 | — | Surface |
| `surfaceRaised` | `#1F232C` | Selected neutral chip, subtle pressed state tint | 1.20:1 | 1.09:1 | Surface |
| `borderHairline` | `#2A2F3A` | 1px decorative dividers & card/input resting border | 1.41:1 | 1.29:1 | Decorative |
| `outlineControl` | `#6E788A` | Active/focused control outline (non-text ≥3:1 target) | 4.24:1 | 3.87:1 | AA Non-text |
| `textPrimary` | `#EAECEF` | Headings, SSIDs, primary labels, active input text | **15.97:1** | **14.56:1** | AAA |
| `textSecondary` | `#9AA2B1` | Field labels, band tags, mid signal (`-61` to `-75 dBm`), inactive tabs | **7.36:1** | **6.71:1** | AA/AAA |
| `textHint` | `#7D8798` | Placeholder hints, subtle timestamps (still AA!) | **5.21:1** | **4.75:1** | AA |
| `accentEmerald` | `#3FB896` | Primary `Scan` CTA fill, strong signal (`-30` to `-60 dBm`), saved state | **7.66:1** | **6.98:1** | AAA/AA+ |
| `accentEmeraldBg` | `#142420` | Subtle tint for saved confirmation readout pill | (`#3FB896` fg = **6.53:1**) | (`#EAECEF` fg = **13.62:1**) | AA/AAA |
| `accentAmber` | `#E8A849` | Weak signal (`≤ -76 dBm`), cooldown countdown, throttle tip banner | **9.11:1** | **8.31:1** | AAA |
| `accentAmberBg` | `#241E15` | Subtle tint for cooldown / throttling notice strip | (`#E8A849` fg = **7.97:1**) | (`#EAECEF` fg = **13.95:1**) | AAA |
| `accentCoral` | `#F07B72` | Missing permission, Location off, scan error, destructive feedback | **7.00:1** | **6.38:1** | AAA/AA+ |
| `accentCoralBg` | `#26191A` | Subtle tint for inline permission/location fix banner | (`#F07B72` fg = **6.29:1**) | (`#EAECEF` fg = **14.35:1**) | AA/AAA |
| `onAccent` | `#0F1115` | Text & icon on filled `#3FB896`, `#E8A849`, or `#F07B72` buttons | — | — | **7.66:1 / 9.11:1 / 7.00:1** |
| `disabledBg` | `#222630` | Disabled `Scan` button background during wait/cooldown | — | — | Surface |
| `disabledFg` | `#858E9E` | Disabled `Scan` button label/icon (readable while waiting!) | **4.58:1** on `#222630` | — | AA |

**Accent reserved for:**
- `#3FB896` (emerald): Primary `Scan` CTA, active `Map`/`Live` tab indicator icon/accent, selected `Spot` / `1x`–`3x` border/text, strong signal (`-30` to `-60 dBm`), saved status readout.
- `#E8A849` (amber): Weak signal (`≤ -76 dBm`), active throttle cooldown countdown (`Wait Xs`), throttle tip icon/text.
- `#F07B72` (coral): Permission/Location-off inline banner, error notice, required-field error border.
- **Never rely on color alone:** Pair signal color with exact numeric `dBm` + band text; pair banners with vector icons + text + action button.

---

## Typography

| Role | Font | Size (`sp`) | Weight | Line Height | Usage |
|------|------|-------------|--------|-------------|-------|
| `Title` | Roboto | 18 | Medium (500) | 1.3 | Top bar title (`Map`, `Live`), sheet title |
| `Button` | Roboto | 16 | Medium (500) | 1.2 | Primary `Scan` CTA |
| `Body` | Roboto | 15 | Regular (400) | 1.35 | Input text, SSID row title, banner message |
| `Label` | Roboto | 13 | Medium (500) | 1.25 | `Building`, `Floor`, `Room`, `Spot`, `Undo`, `Export`, `1x`/`3x`, tabs |
| `Caption` | Roboto | 12 | Regular (400) | 1.3 | Short cooldown tip, inline validation hint, empty hint |
| `Telemetry` | Monospace | 14 | Medium (500) | 1.2 | `dBm` readout (`-54 dBm`), `scan_id`, countdown (`42s`) — tabular figures |
| `TelemetrySmall` | Monospace | 12 | Regular (400) | 1.2 | `BSSID` (`A4:2B:8C:11:22:33`), `freq_mhz` / band pill |

**Font rules:**
- All sizes respect Android font scaling (`sp`); avoid fixed text-container heights that clip at 200% font scale (except list row fallback min-height behavior if scaled).
- Telemetry (`BSSID`, `dBm`, `freq_mhz`, `scan_id`, cooldown seconds) MUST use monospace + `FontFeature.tabularFigures()` so digits never shift horizontally during updates.

---

## Spacing & Layout Scale

Base rhythm: `4dp` / `8dp` grid.

| Token | Value | Usage |
|-------|-------|-------|
| `xs` | `4dp` | Label-to-value micro gap, icon-to-text inline gap |
| `sm` | `8dp` | Gap between adjacent chips/buttons, dense row inner padding |
| `gap` | `12dp` | Standard control gap inside input rows and action dock |
| `md` | `16dp` | Screen horizontal gutter (compact `<600dp`), card/banner padding |
| `lg` | `24dp` | Wide-screen (`≥600dp`) horizontal gutter, major section spacing |
| `targetMin` | `48dp` | Minimum interactive touch target (Android Material rule) |
| `ctaHeight` | `56dp` | Primary `Scan` CTA height |
| `tabBarHeight` | `68dp` | Bottom navigation bar height (`Map`, `Live`) + SafeArea bottom inset |

**Responsive Rules (`SafeArea` wrapped):**
- **Compact (`<600dp`, phones):** Single column; `16dp` horizontal padding; `Building` + `Floor` side-by-side (60% / 40% flex); `Room` full width; `Spot` chip row wraps gracefully (`Wrap`).
- **Medium / Wide (`≥600dp`, foldables/tablets):** Centered max-width container (`640dp`) with `24dp` horizontal padding so inputs and the `Scan` bar never stretch awkwardly edge-to-edge.
- Always wrap top and bottom bars in `SafeArea` (edge-to-edge Android 15 safe). Do not let the AP preview list hide behind the sticky bottom `Scan` dock.

---

## Zero-Jargon Copywriting Contract

Strictly minimal plain English. **NO** technical explanations, **NO** marketing copy, **NO** decorative paragraphs.

| Element | Exact Copy |
|---------|------------|
| App name (launcher) | `Campus Mapper` |
| Tab 1 | `Map` |
| Tab 2 | `Live` |
| Field labels | `Building` · `Floor` · `Room` · `Spot` |
| Spot chips (optional) | `center` · `door` · `corner` |
| Primary CTA (ready) | `Scan` |
| Primary CTA (scanning) | `Scanning…` |
| Primary CTA (cooldown) | `Wait {s}s` |
| Burst toggle | `1x` · `3x` |
| Burst progress readout | `Scan {i} of 3…` |
| Secondary actions | `Undo` · `Export` |
| Post-scan readout (5 GHz) | `{n} saved · 5 GHz {AA:BB:CC} · {rssi} dBm` |
| Post-scan readout (fallback) | `{n} saved · {band} {AA:BB:CC} · {rssi} dBm` |
| Post-scan readout (0 APs) | `0 APs found` |
| Permission missing banner | `Location access needed` + button `Allow` |
| Permission denied forever | `Location access blocked` + button `Settings` |
| System Location off banner | `Location is off` + button `Turn on` |
| Throttling / cooldown tip | `Developer Options -> Wi-Fi scan throttling` |
| Scan failed / timeout notice | `Scan timed out. Try again.` |
| Required field inline error | `Required` |
| Empty preview heading | `No scans yet` |
| Empty preview body | `Enter location labels and tap Scan.` |
| Hidden SSID fallback | `(hidden)` |
| Band labels | `2.4 GHz` · `5 GHz` · `6 GHz` |
| Undo confirmation | `Removed last scan` |
| Export empty notice | `No scans yet` |
| `Live` tab heading | `Live` |
| `Live` tab placeholder | `Coming next` |

*(No emojis anywhere in UI chrome or status labels. Vector Material icons only.)*

---

## Screen Wireframes

### 1. `Map` Tab (Compact Phone, Portrait, Dark `#0F1115`)

```text
┌──────────────────────────────────────────────┐
│  SafeArea (status bar)                       │
│  Map                        [Undo] [Export]  │ ← 56dp top bar, 48dp icon/text targets
├──────────────────────────────────────────────┤
│  ┌────────────────────────────────────────┐  │ ← Inline banner (ONLY when needed)
│  │ (!) Location is off         [Turn on]  │  │   bg #26191A · border #F07B72 (1px)
│  └────────────────────────────────────────┘  │
│                                              │
│  ┌──────────────────────┐ ┌───────────────┐  │
│  │ Building             │ │ Floor         │  │ ← Sticky (persisted), bg #181B22,
│  │ Engineering          │ │ 2             │  │   border #2A2F3A (1px), 52dp min-h
│  └──────────────────────┘ └───────────────┘  │
│  ┌────────────────────────────────────────┐  │
│  │ Room                                   │  │ ← Quick input, bg #181B22
│  │ 204                                    │  │
│  └────────────────────────────────────────┘  │
│  Spot   (center)  ( door )  (corner)         │ ← Optional toggle chips, 48dp tap height
│                                              │
│  ┌────────────────────────────────────────┐  │ ← Compact factual readout pill (after scan)
│  │ ● 14 saved · 5 GHz A4:2B:8C · -54 dBm  │  │   bg #142420 · mono metrics
│  └────────────────────────────────────────┘  │
│  (When throttled, amber strip instead:)      │
│  ┌────────────────────────────────────────┐  │
│  │ ⏱ Wait 42s · Developer Options ->      │  │   bg #241E15 · text #E8A849
│  │   Wi-Fi scan throttling                │  │
│  └────────────────────────────────────────┘  │
│                                              │
│  Recent                                14 AP │ ← Plain section label + mono count
│  ┌────────────────────────────────────────┐  │ ← ListView.builder (itemExtent: 56)
│  │ Eduroam              5 GHz   -54 dBm   │  │   dBm #3FB896 (strong)
│  │ A4:2B:8C:11:22:33                      │  │   BSSID mono #9AA2B1
│  ├────────────────────────────────────────┤  │   1px divider #2A2F3A
│  │ CampusGuest        2.4 GHz   -67 dBm   │  │   dBm #9AA2B1 (mid)
│  │ A4:2B:8C:11:22:30                      │  │
│  ├────────────────────────────────────────┤  │
│  │ (hidden)           2.4 GHz   -81 dBm   │  │   dBm #E8A849 (weak)
│  │ 0C:8E:29:44:10:02                      │  │
│  └────────────────────────────────────────┘  │
├──────────────────────────────────────────────┤
│  ┌──────────────┐ ┌───────────────────────┐  │ ← Bottom thumb-zone dock (bg #181B22,
│  │ [ 1x | 3x ]  │ │         Scan          │  │   1px top border #2A2F3A)
│  └──────────────┘ └───────────────────────┘  │   1x/3x: 48dp+ · Scan: 56dp, #3FB896
├──────────────────────────────────────────────┤
│         [ Map ]              [ Live ]        │ ← Bottom NavigationBar (68dp + SafeArea)
└──────────────────────────────────────────────┘
```

### 2. `Live` Tab (Minimal Phase 2 Placeholder)

```text
┌──────────────────────────────────────────────┐
│  SafeArea (status bar)                       │
│  Live                                        │
├──────────────────────────────────────────────┤
│                                              │
│                                              │
│                   (icon)                     │ ← Icons.my_location_outlined, #7D8798
│                Coming next                   │ ← #9AA2B1, 15sp
│                                              │
│                                              │
├──────────────────────────────────────────────┤
│         [ Map ]              [ Live ]        │
└──────────────────────────────────────────────┘
```

---

## Component Specifications

1. **Inline Fix Banner (Permission / Location Toggle)**
   - Shown only when Precise Location permission is missing OR system Location service is off.
   - Surface `#26191A`, 1px border `#F07B72`, corner radius `10dp`, padding `12dp`.
   - Left vector icon (`Icons.location_off_outlined`, `20dp`, `#F07B72`), concise message (`#EAECEF`, `14sp`), right action button (`48dp` min height, `#F07B72` fill with `#0F1115` text OR outlined `#F07B72` text button).
2. **Label Inputs (`Building`, `Floor`, `Room`)**
   - `TextField` filled `#181B22`, corner radius `10dp`, resting border 1px `#2A2F3A`, focused border `1.5px` `#3FB896`, error border `1.5px` `#F07B72`.
   - `textInputAction`: `next` (`Building` → `Floor` → `Room`) and `done` on `Room`.
   - `Building` and `Floor` saved immediately on change to `shared_preferences`.
3. **Spot Chips (`center`, `door`, `corner`)**
   - Single-select optional toggle (`Wrap` with `8dp` gap). Visual height `36dp`, padded tap target `48dp`.
   - Unselected: `#181B22` fill, 1px `#2A2F3A` border, `#9AA2B1` text.
   - Selected: `#142420` fill, 1px `#3FB896` border, `#3FB896` text + `Icons.check` (`16dp`).
4. **Compact Readout / Throttle Strip**
   - Single clean surface strip (no multi-card KPI dashboard).
   - Saved state: `#142420` fill, 1px `#2A2F3A` border, `#3FB896` dot/check icon, monospace metrics (`{n} saved · 5 GHz {AA:BB:CC} · {rssi} dBm`).
   - Throttle/cooldown state: `#241E15` fill, 1px `#E8A849` border, `#E8A849` icon + live countdown + `Developer Options -> Wi-Fi scan throttling`.
   - Error state: `#26191A` fill, 1px `#F07B72` border, `#F07B72` icon + short message.
5. **Recent Scan List (`ListView.builder`)**
   - `itemExtent: 56` (scales cleanly or wraps carefully at high system font scale; use `minHeight: 56` when `MediaQuery.textScalerOf(context).scale(1) > 1.3`).
   - Row structure:
     - Left column: SSID (`#EAECEF`, 15sp, ellipsis) + monospace BSSID (`#9AA2B1`, 12sp).
     - Right column: band label (`5 GHz` / `2.4 GHz` / `6 GHz`, monospace 12sp, `#9AA2B1`) + RSSI (`-54 dBm`, monospace 14sp Medium, colored by signal tier).
   - Signal tier colors:
     - Strong (`-30` to `-60 dBm`): `#3FB896`
     - Mid (`-61` to `-75 dBm`): `#9AA2B1`
     - Weak (`≤ -76 dBm`): `#E8A849`
   - Separated by 1px `#2A2F3A` hairline. Zero shadows.
6. **Bottom Thumb-Zone Action Dock**
   - Anchored directly above bottom tab bar; `#181B22` surface, 1px top `#2A2F3A` hairline, `12dp` vertical / `16dp` horizontal padding.
   - Left: `1x` / `3x` segmented toggle (`48dp` height, `#0F1115` track, `#142420` + `#3FB896` border active segment).
   - Right (`Expanded`): `Scan` primary `FilledButton` (`56dp` height, `12dp` radius, `#3FB896` fill, `#0F1115` label + `Icons.wifi_find_outlined` when ready; `#222630` fill + `#858E9E` text + compact spinner when scanning or countdown when throttled).
7. **Top Bar Actions (`Undo`, `Export`)**
   - Plain icon+label or compact text buttons with `48dp` minimum height and `8dp` gap (`Icons.undo`, `Icons.ios_share` / `Icons.share_outlined` — Material vector icons).
   - Disabled cleanly when no scans exist (`38%` / `#858E9E` muted visual, non-tappable).

---

## Motion & Haptics

- **Motion budget:** Subtle (2/10). Transitions 100–200ms (`ease-out`) using opacity/transform only; disable non-essential animation when `MediaQuery.disableAnimationsOf(context)` is true.
- **Haptics:**
  - `Spot` chip or `1x`/`3x` toggle: `HapticFeedback.selectionClick()`
  - `Scan` tapped: `HapticFeedback.lightImpact()`
  - Scan saved successfully: `HapticFeedback.mediumImpact()`
  - Error / blocked / throttled tap: no misleading success haptic (visual feedback only).

---

## UI Considerations

Applicable state considerations resolved: 7 covered, 1 backstop, 0 unresolved.

| Category | Element(s) | Status | Resolution / Reason |
|----------|------------|--------|---------------------|
| empty | AP preview list & CSV actions | ✅ covered | Empty state renders `No scans yet` / `Enter location labels and tap Scan.`; `Undo` and `Export` disabled |
| loading | `Scan` button & readout | ✅ covered | `Scan` disabled with `Scanning…` (or `Scan i of 3…`) and subtle progress indicator while awaiting fresh scan |
| error | Permission / Location / timeout | ✅ covered | Inline dark coral banner with fix action button (`Allow` / `Settings` / `Turn on`) or short timeout notice |
| cooldown | Throttle strip & `Scan` button | ✅ covered | Live amber countdown (`Wait Xs`) + `Developer Options -> Wi-Fi scan throttling`; `Scan` disabled until `0s` |
| populated | Recent AP preview (`ListView.builder`) | ✅ covered | Sorted strongest RSSI first; SSID, monospace BSSID, band, monospace dBm |
| partial | 0 APs or missing 5 GHz band | ✅ covered | `0 APs found` without writing empty rows; readout falls back to strongest available band when no 5 GHz AP exists |
| long-text | Long SSIDs / 200% font scale | 🧪 backstop | Widget check with 40-char SSID and `textScaleFactor: 2.0` verifies ellipsis and no `RenderFlex overflow` |
| overflow | Narrow 360dp & wide ≥600dp screens | ✅ covered | `SafeArea`, `Wrap` for `Spot` chips, centered `maxWidth: 640` on tablets/foldables |

---

## Checker Sign-Off

- [x] Dimension 1 Copywriting: PASS (zero-jargon plain labels, exact readouts)
- [x] Dimension 2 Visuals: PASS (wireframes, vector Material icons only, no emojis)
- [x] Dimension 3 Color: PASS (strict dark mode, WCAG ratios verified ≥4.5:1 for all text/accents on `#0F1115` and `#181B22`)
- [x] Dimension 4 Typography: PASS (`Roboto` + tabular monospace telemetry, `sp` scaling)
- [x] Dimension 5 Spacing: PASS (4/8/12/16/24dp rhythm, ≥48dp targets, 56dp primary CTA, `SafeArea`)
- [x] Dimension 6 Registry Safety: PASS (built-in Flutter Material 3 only — no untrusted UI kits)
- [x] Dimension 7 Inventory Provenance: PASS (Flutter built-in widgets declared; zero external UI kit inventory claimed)

**Approval:** approved 2026-12-19
