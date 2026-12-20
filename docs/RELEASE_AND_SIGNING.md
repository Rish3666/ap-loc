# Release, Signing & Device Testing Runbook

All three apps share repository `Rish3666/ap-loc` using **isolated tag namespaces** so in-app updaters never collide:

| App | Tag Pattern | APK Asset Pattern | Release Workflow |
| --- | --- | --- | --- |
| **Campus Mapper** (`mobile/`) | `v0.0.x` | `campus-mapper-X.Y.Z.apk` | `.github/workflows/android-release.yml` |
| **locopin(prof.)** (`knock/`) | `knock-v*` | `locopin(prof.)-vX.Y.Z.apk` (`knock-*.apk` legacy) | `.github/workflows/knock-release.yml` |
| **locopin(stu.)** (`knockit/`) | `knockit-v*` | `knockit-vX.Y.Z.apk` | `.github/workflows/knockit-release.yml` |

---

## 1. Permanent Signing Keystore Setup (`KNOCKIT`)

### Why this matters
In `v0.0.1` → `v0.0.2`, GitHub Actions rebuilt `knockit-v0.0.1.apk` with an **ephemeral random runner debug keystore** and overwrote the local-key APK via `--clobber`. Android rejected the in-app update with:
> `App not installed as package conflicts with an existing package.`

Using **one permanent keystore** across both local and CI builds prevents this permanently.

### One-time setup (never commit `.jks` or `keystore.properties`!)

1. **Generate the keystore outside the repo:**
   ```bash
   mkdir -p ~/.config/knockit
   keytool -genkeypair -v \
     -keystore ~/.config/knockit/knockit-release.jks \
     -alias knockit \
     -keyalg RSA -keysize 2048 -validity 10000
   ```
   > **Back up `~/.config/knockit/knockit-release.jks` and its password securely.** Losing it prevents in-place updates for installed users.

2. **Create gitignored `knockit/keystore.properties`:**
   ```properties
   storeFile=/Users/rishvarma/.config/knockit/knockit-release.jks
   storePassword=<YOUR_STORE_PASSWORD>
   keyAlias=knockit
   keyPassword=<YOUR_KEY_PASSWORD>
   ```
   Confirm `knockit/.gitignore` ignores `keystore.properties`, `*.jks`, and `*.keystore`.

3. **Upload the 4 GitHub Actions secrets:**
   ```bash
   base64 -i ~/.config/knockit/knockit-release.jks | tr -d '\n' | gh secret set KNOCKIT_KEYSTORE_BASE64
   gh secret set KNOCKIT_KEYSTORE_PASSWORD
   gh secret set KNOCKIT_KEY_ALIAS --body "knockit"
   gh secret set KNOCKIT_KEY_PASSWORD
   ```

4. **Verify every release APK uses the permanent key (not `CN=Android Debug`):**
   ```bash
   keytool -printcert -jarfile knockit/app/build/outputs/apk/release/app-release.apk | grep -E "Owner:|SHA256:"
   ```

---

## 2. Publishing a New `KNOCKIT` Release

> **Status (2026-12-20):** Permanent keystore, `knockit/keystore.properties`, the 4 GitHub Actions secrets, `signingConfigs.create("release")`, and the no-clobber workflow are configured, and `knockit-v0.0.3` is published as a pre-release.

1. Bump `versionCode` (strictly increasing integer) and `versionName` in `knockit/app/build.gradle.kts`.
2. Build & test locally (requires JDK 17 + Android SDK 36/37):
   ```bash
   export JAVA_HOME=/Library/Java/JavaVirtualMachines/jdk-17.jdk/Contents/Home
   export ANDROID_HOME=/Users/rishvarma/Library/Android/sdk
   cd /Users/rishvarma/ap-loc/knockit
   ./gradlew testDebugUnitTest assembleRelease --no-daemon
   ```
3. Commit, push `main`, tag `knockit-vX.Y.Z`, and push the tag:
   ```bash
   git tag -a knockit-v0.0.3 -m "KNOCKIT v0.0.3"
   git push origin main knockit-v0.0.3
   ```
4. Let `.github/workflows/knockit-release.yml` build, sign with the GitHub Actions keystore secrets, generate `.sha256`, and publish — **or** upload locally **with the same keystore** and skip duplicate CI `--clobber`.

---

## 3. Android Device Testing Checklist

### `KNOCKIT` (Student App)
- Install APK (enable **Install unknown apps** if prompted).
- Verify animated **`KNOCKIT`** splash dissolves into the home screen.
- **Launch update prompt:** with an older version installed (`v0.0.3` → `v0.0.4`), confirm `UpdateAvailableDialog` pops *after* splash finishes on every cold launch until updated (`Later` dismisses for current session only).
- **Permission flow:** tap **Update now** → confirm Android redirects cleanly to **Install unknown apps** → returning to `KNOCKIT` resumes installation automatically.
- **Theme & contrast:** check **OLED Dark**, **Morning**, and **System** — verify `0 live` pills, floor badges, room pills, search bar, and `StatusPill` are all crisp and readable.
- **Live UX:** toggle **Preview Law-block** (or test with `KNOCK` live), search professors/rooms, scrub floor capsules (`All`, `G`, `1`–`4`), pin/unpin, drag-dismiss `FacultyDetailSheet`, and test **Share**.

### Local USB Install Shortcut
```bash
adb install -r /Users/rishvarma/ap-loc/knockit/app/build/outputs/apk/release/app-release.apk
```
*(If upgrading from pre-keystore `v0.0.1`/`v0.0.2` to permanent-key `v0.0.3`, run `adb uninstall app.knockit` once first.)*

### Campus Mapper (`mobile/`) Field Tip
Android limits foreground Wi-Fi scans to **4 scans / 2 minutes** by default. On a dedicated surveying phone:
**Settings → System → Developer options → Wi-Fi scan throttling → Off**.
