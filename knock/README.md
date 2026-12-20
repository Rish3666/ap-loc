# KNOCK — Professor App (`knock/`)

Standalone Flutter Android app for Woxsen University faculty (`edu.woxsen.knock`).
Installs side-by-side alongside **Campus Mapper** (`mobile/`, `edu.campus.campus_mapper`) and **KNOCKIT** (`knockit/`).

## Releasing an Update

The in-app updater checks GitHub Releases (`Rish3666/ap-loc`) for tags matching `knock-v*`:

1. Bump `version:` in `knock/pubspec.yaml` (e.g. `0.0.3+3`) **and** `KnockBrand.version` in `knock/lib/core/brand.dart` (e.g. `'0.0.3'`). The build number (`+N`) **must** strictly increase on every release.
2. Tag and push using the `knock-v` prefix:
   ```bash
   git tag -a knock-v0.0.3 -m "KNOCK v0.0.3"
   git push origin knock-v0.0.3
   ```
3. Mark the GitHub release as **pre-release** while in testing (`includePreReleases = true`).
4. Attach an APK asset named **`knock-vX.Y.Z.apk`** (or starting with `knock-` and ending in `.apk`).
5. **Signing requirement:** Every release APK **must** be signed with the **exact same keystore** as the installed app, or Android will refuse to install the update over it.
