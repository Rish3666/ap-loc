# PinHere — Professor App (`knock/`)

Standalone Flutter Android app for Woxsen University faculty (`edu.woxsen.knock`).
Installs side-by-side alongside **Campus Mapper** (`mobile/`, `edu.campus.campus_mapper`) and **PinWhere** (`knockit/`).

## Releasing an Update

The in-app updater checks GitHub Releases (`Rish3666/ap-loc`) for tags matching `knock-v*` (kept for backward compatibility so existing installs detect updates):

1. Bump `version:` in `knock/pubspec.yaml` (e.g. `0.0.14+14`) **and** `KnockBrand.version` in `knock/lib/core/brand.dart` (e.g. `'0.0.14'`). The build number (`+N`) **must** strictly increase on every release.
2. Tag and push using the `knock-v` prefix:
   ```bash
   git tag -a knock-v0.0.14 -m "PinHere v0.0.14"
   git push origin knock-v0.0.14
   ```
3. Mark the GitHub release as **pre-release** while in testing (`includePreReleases = true`).
4. GitHub Actions publishes the APK asset named **`PinHere-vX.Y.Z.apk`** (the updater also accepts legacy `locopin*` and `knock-*` asset names while rejecting `knockit-*` / `PinWhere-*`).
5. **Signing requirement:** Every release APK **must** be signed with the **exact same keystore** as the installed app, or Android will refuse to install the update over it.
