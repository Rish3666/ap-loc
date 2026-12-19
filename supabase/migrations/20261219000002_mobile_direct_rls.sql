-- =============================================================================
-- ap-loc Direct Mobile <-> Supabase RLS & Auto-Refresh Trigger
-- Hosted Supabase project : pro loc tra (ref: mneisdmohpqxtxcajzgc)
--
-- Security model (no FastAPI server needed):
--   - Mobile app embeds ONLY the public publishable key (`sb_publishable_...`).
--   - `public.survey_scans`: write-only for `anon`/`authenticated` (INSERT with
--     row validation checks; NO SELECT/UPDATE/DELETE so raw logs stay private).
--   - `public.access_points`: read-only for `anon`/`authenticated` (aggregated
--     BSSID -> room lookup, no SSIDs, device models, or raw timestamps).
--   - `private.refresh_access_points_after_insert()`: non-exposed SECURITY
--     DEFINER trigger function (zero EXECUTE grant to PUBLIC/anon/authenticated)
--     that atomically rebuilds `public.access_points` once per INSERT batch.
-- =============================================================================

CREATE SCHEMA IF NOT EXISTS private;
REVOKE ALL ON SCHEMA private FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION private.refresh_access_points_after_insert()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
    PERFORM public.refresh_access_points();
    RETURN NULL;
END;
$$;

REVOKE ALL ON FUNCTION private.refresh_access_points_after_insert()
FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_survey_scans_refresh_aps ON public.survey_scans;
CREATE TRIGGER trg_survey_scans_refresh_aps
    AFTER INSERT ON public.survey_scans
    FOR EACH STATEMENT
    EXECUTE FUNCTION private.refresh_access_points_after_insert();

-- Write-only raw survey ingestion for mobile app (must send Prefer: return=minimal)
GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT INSERT ON TABLE public.survey_scans TO anon, authenticated;
GRANT USAGE, SELECT ON SEQUENCE public.survey_scans_id_seq TO anon, authenticated;

DROP POLICY IF EXISTS "mobile_insert_survey_scans" ON public.survey_scans;
CREATE POLICY "mobile_insert_survey_scans"
    ON public.survey_scans
    FOR INSERT
    TO anon, authenticated
    WITH CHECK (
        length(trim(scan_id)) > 0
        AND timestamp_ms >= 0
        AND length(trim(building)) > 0
        AND length(trim(floor)) > 0
        AND length(trim(room)) > 0
        AND length(trim(bssid)) > 0
        AND rssi_dbm >= -120 AND rssi_dbm <= 0
        AND freq_mhz >= 2400 AND freq_mhz <= 7125
    );

-- Read-only aggregated AP lookup table for mobile Live tracking
GRANT SELECT ON TABLE public.access_points TO anon, authenticated;

DROP POLICY IF EXISTS "mobile_read_access_points" ON public.access_points;
CREATE POLICY "mobile_read_access_points"
    ON public.access_points
    FOR SELECT
    TO anon, authenticated
    USING (true);
