# supabase

Database schema and migrations for the `ap-loc` hosted Supabase PostgreSQL project (`pro loc tra`, ref: `mneisdmohpqxtxcajzgc`). No FastAPI middleware is required: the Flutter app connects directly over HTTPS PostgREST using only the public publishable key (`sb_publishable_...`).

## Migrations

1. [`migrations/20261219000001_initial_ap_loc_schema.sql`](migrations/20261219000001_initial_ap_loc_schema.sql)
   - `public.survey_scans` — exact 11-column CSV rows (`id`, `scan_id`, `timestamp_ms`, `device_model`, `building`, `floor`, `room`, `spot`, `ssid`, `bssid`, `rssi_dbm`, `freq_mhz`) + indexes on `bssid`, `scan_id`, and `(building, floor, room)`.
   - `public.access_points` — aggregated AP lookup keyed by lowercase `bssid` (`building`, `floor`, `room`, `band_ghz`, `median_rssi`, `sample_count`, `is_shared_zone`).
   - `public.refresh_access_points()` — rebuilds `public.access_points`, ignoring readings weaker than `-85 dBm` or APs seen in fewer than 2 distinct scans.
2. [`migrations/20261219000002_mobile_direct_rls.sql`](migrations/20261219000002_mobile_direct_rls.sql)
   - `public.survey_scans`: `INSERT`-only RLS for `anon`/`authenticated` (clients must send `Prefer: return=minimal`; raw logs cannot be queried or deleted).
   - `public.access_points`: `SELECT`-only RLS for `anon`/`authenticated` (aggregated BSSID lookup without SSIDs, device models, or timestamps).
   - `private.refresh_access_points_after_insert()`: non-exposed statement-level trigger function that automatically refreshes `public.access_points` after every `INSERT` batch.

## Security Rules

- Only `sb_publishable_...` may be embedded in `mobile/`.
- NEVER commit `sb_secret_...`, `service_role`, database passwords, `.env`, or real campus CSV dumps.
