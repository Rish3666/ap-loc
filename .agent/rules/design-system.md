# Design System Rule — PinHere / PinWhere ("Find the right door.")

Apply this rule to every screen, component, and test in `/knock` (`PinHere`, professor app) and `/knockit` (`PinWhere`, student app). Keep `/mobile` (`edu.campus.campus_mapper`, Campus Mapper scanner) untouched.

- **Brand:** Professor app (`knock/`): `appName = "PinHere"`. Student app (`knockit/`): `appName = "PinWhere"`. Tagline: `"Find the right door."` (`lib/core/brand.dart`). Zero fake/demo professors or scan data in `lib/`.
- **Door Mark Logo:** Reusable `DoorMark(progress: 0..1)` (`lib/core/widgets/door_mark.dart`) — rounded-rect frame, left-hinged door panel, round handle dot. Used statically in onboarding/profile header and as the Android adaptive + Android 13 `<monochrome>` launcher icon (`res/drawable/ic_launcher_foreground.xml`, `res/mipmap-anydpi-v26/`).
- **Three persisted themes (`AppThemeMode`):**
  1. **OLED Dark** (default): `#000000` background + faint radial aurora (`#0B3B3F` 18% top-left, `#0A1F3D` 14% bottom-right); glass fill white 6%, border white 10%; primary button `#E8EDF2` / black text.
  2. **Morning** (light): vertical gradient `#CFE3F5` → `#F1E6D3` → `#D6E5D8`; glass fill white 55%, border white 70%; text `#0B1220`; primary button `#0B1530` / white text.
  3. **System**: follows Android light/dark (`Morning` in light, `OLED Dark` in dark).
- **Glass & Header Rules:** `AuroraBackground` static behind every screen; `GlassCard` has no shadow and no per-card `BackdropFilter` (blur `24` ONLY on floating nav). `KnockHeader` uses a balanced 3-slot `Row` (`44px` spacer · centered `FittedBox` wordmark (`PinHere` / `PinWhere`) · `44px` theme cycler) so the icon can never overlap the wordmark.
- **Allowed accent colors:** Availability chips when selected only (`Free` `#34C759`, `Busy` `#FF9F0A`, `Off duty` `#FF453A`, `In class` white) + live/sharing green dot and ON switch track (`#34D399` / `#34C759`).
- **Simple time pickers:** Use `showSimpleTimeSheet` / `KnockTimePickerControl` (24-hour `00–23` : `00–59` scroll wheel + up/down buttons + direct-type input) — never radial clock dials.
- **Opening splash animation (`SplashDoor`):** Cold start only (never replays on resume), up to `2.0 s`, single `AnimationController` with `RepaintBoundary` + `CustomPainter(repaint:)` (no `saveLayer`/`BackdropFilter`), `HapticFeedback.lightImpact()` on swing start, tap to skip (`150 ms` fade), reduce-motion aware (`200 ms` fade). Native Android `values-v31/styles.xml` uses `#000000` background + door foreground icon.
