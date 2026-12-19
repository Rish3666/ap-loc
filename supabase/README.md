# supabase

Single-table database schema and migrations for the `ap-loc` hosted Supabase PostgreSQL project (`pro loc tra`, ref: `mneisdmohpqxtxcajzgc`). The Flutter app connects directly over HTTPS PostgREST using only the public publishable key (`sb_publishable_...`).

## Current Schema (Single Table + Live View)

- **Sole table — `public.survey_scans`** (`id`, `scan_id`, `timestamp_ms`, `device_model`, `building`, `floor`, `room`, `spot`, `ssid`, `bssid`, `rssi_dbm`, `freq_mhz`) with indexes on `bssid`, `(bssid, rssi_dbm DESC)`, `scan_id`, and `(building, floor, room)`.
- **Live view — `public.access_points`** (`WITH (security_invoker = true)`) computed on the fly from `public.survey_scans`, including **`ssid`**, `bssid`, `building`, `floor`, `room`, `band_ghz`, `median_rssi`, `sample_count`, `is_shared_zone`, `is_5ghz`, and `priority_rank` for all scanned rooms (`>= 1` scan).

## Migrations

1. [`migrations/20261219000001_initial_ap_loc_schema.sql`](migrations/20261219000001_initial_ap_loc_schema.sql) — initial schema.
2. [`migrations/20261219000002_mobile_direct_rls.sql`](migrations/20261219000002_mobile_direct_rls.sql) — direct mobile RLS.
3. [`migrations/20261219000003_single_table_survey_scans.sql`](migrations/20261219000003_single_table_survey_scans.sql) — drops `public.access_points` table + triggers, keeps `public.survey_scans` as the sole table, and creates the `security_invoker` `public.access_points` view with `ssid`.

## Security Rules

- Only `sb_publishable_...` may be embedded in `mobile/`.
- NEVER commit `sb_secret_...`, `service_role`, database passwords, `.env`, or real campus CSV dumps.
