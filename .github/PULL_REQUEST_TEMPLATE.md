## Summary

<!-- Describe what this PR changes and why. -->

## Affected Component(s)

- [ ] `mobile/` — Campus Mapper (survey logger)
- [ ] `knock/` — PinHere (professor app)
- [ ] `knockit/` — PinWhere (student app)
- [ ] `supabase/` — migrations, RLS, or `locate_room` RPC
- [ ] `scripts/` / `docs/` / `.github/`

## Verification

<!-- Paste exact command results (exit codes / test counts). -->

- [ ] Flutter: `flutter analyze` & `flutter test` passed *(if `mobile/` or `knock/` changed)*
- [ ] Kotlin: `./gradlew testDebugUnitTest assembleRelease --no-daemon` passed *(if `knockit/` changed)*
- [ ] SQL: migration is idempotent and RLS policies verified *(if `supabase/` changed)*

## Safety & Release Checklist

- [ ] No secrets (`service_role`, `sb_secret_`, JWTs), `.env` files, keystores (`*.jks`), `key.properties`, `keystore.properties`, or `local.properties` committed
- [ ] No raw campus Wi-Fi CSV dumps or personal data committed
- [ ] Package / `applicationId` unchanged (preserves in-place updates)
- [ ] If cutting a release, version code / build number strictly bumped and permanent signing keystore used
