# locopin(prof.) — Professor App (`knock/`)

Standalone Flutter Android app for Woxsen University faculty (`edu.woxsen.knock`).
Launcher label is **`locopin(prof.)`**; in-app UI brand is **`locopin`**.
Installs side-by-side alongside **Campus Mapper** (`mobile/`, `edu.campus.campus_mapper`) and **`locopin(stu.)`** (`knockit/`).

## Releasing an Update

The in-app updater checks GitHub Releases (`Rish3666/ap-loc`) for tags matching `knock-v*` (preserved so existing `v0.0.5` installs still detect updates):

1. Bump `version:` in `knock/pubspec.yaml` (e.g. `0.0.6+6`) **and** `KnockBrand.version` in `knock/lib/core/brand.dart` (e.g. `'0.0.6'`). The build number (`+N`) **must** strictly increase on every release.
2. Tag and push using the `knock-v` prefix:
   ```bash
   git tag -a knock-v0.0.6 -m "locopin(prof.) v0.0.6"
   git push origin knock-v0.0.6
   ```
3. Mark the GitHub release as **pre-release** while in testing (`includePreReleases = true`).
4. Attach an APK asset named **`locopin(prof.)-vX.Y.Z.apk`** / **`locopin.prof.-vX.Y.Z.apk`** (GitHub Releases sanitizes `(` and `)` to `.` in uploaded asset filenames; the updater also accepts `locopin*.apk` and legacy `knock-*.apk` while rejecting `knockit-*.apk`).
5. **Signing requirement:** Every release APK **must** be signed with the **exact same keystore** as the installed app, or Android will refuse to install the update over it.
