# Security Policy

## Supported Versions

Security fixes are applied only to the latest release of each app on `main`:

| App | Directory | Supported Release Line |
| --- | --- | --- |
| **Campus Mapper** | `mobile/` | Latest `v0.0.x` tag |
| **PinHere** (Professor) | `knock/` | Latest `knock-v*` tag |
| **PinWhere** (Student) | `knockit/` | Latest `knockit-v*` tag |
| **Supabase Backend** | `supabase/` | Current production migrations |

## Reporting a Vulnerability

**Do not open a public GitHub issue for security vulnerabilities.**

Please report security issues privately using **GitHub Security Advisories** (`Security` tab → **Report a vulnerability** on `Rish3666/ap-loc`).

Include as much detail as helpful:

- Affected component (`mobile/`, `knock/`, `knockit/`, `supabase/`, or CI workflow)
- Clear description and impact
- Steps to reproduce or minimal proof of concept
- Suggested mitigation (if any)

We aim to acknowledge reports within **72 hours** and coordinate a fix before any public disclosure.

## Scope & Security Expectations

Areas of highest priority:

- **Supabase RLS & RPCs:** Unauthorized reads/writes on `public.faculty_locations` or `public.survey_scans`, or abuse/bypass of `public.locate_room`.
- **Key & Credential Safety:** Accidental exposure of `service_role` keys, `sb_secret_` keys, signing keystores (`*.jks`), or `key.properties`/`keystore.properties`. *(Note: `sb_publishable_` / legacy `anon` keys are intentionally public client keys protected by Row-Level Security.)*
- **In-App APK Updates:** SHA-256 verification bypass, redirect handling, or untrusted APK installation in `knock/` or `knockit/`.
- **Privacy:** Unintended exposure of live location data, emails, device identifiers, or raw survey dumps.
