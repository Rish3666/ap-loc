-- =============================================================================
-- ap-loc Real Schema Migration (Phase 2)
-- Hosted Supabase project : pro loc tra (ref: mneisdmohpqxtxcajzgc)
-- CSV compatibility       : Exact 11-column contract defined in data/README.md
--   scan_id,timestamp_ms,device_model,building,floor,room,spot,ssid,bssid,rssi_dbm,freq_mhz
--
-- How to apply:
--   1. Supabase MCP : call apply_migration (name: initial_ap_loc_schema)
--   2. SQL Editor   : paste and execute in Supabase Dashboard -> SQL Editor
--
-- Note (live DB state inspected 2026-12-19):
--   The existing `pro loc tra` database currently has EMPTY legacy tables with
--   different column names (`captured_at`/`phone_model`/`block`/`room_code`/
--   `rssi`/`frequency_mhz`) and no `refresh_access_points()` RPC. Because
--   `CREATE TABLE IF NOT EXISTS` will not replace existing tables, drop the
--   empty legacy tables first ONLY after confirming they hold 0 rows:
--     DROP TABLE IF EXISTS public.access_points;
--     DROP TABLE IF EXISTS public.survey_scans;
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Raw real survey scans (1 row per detected AP observation)
-- -----------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.survey_scans (
    id           BIGSERIAL PRIMARY KEY,
    scan_id      TEXT NOT NULL CHECK (length(trim(scan_id)) > 0),
    timestamp_ms BIGINT NOT NULL CHECK (timestamp_ms >= 0),
    device_model TEXT,
    building     TEXT NOT NULL CHECK (length(trim(building)) > 0),
    floor        TEXT NOT NULL CHECK (length(trim(floor)) > 0),
    room         TEXT NOT NULL CHECK (length(trim(room)) > 0),
    spot         TEXT NULL,
    ssid         TEXT NULL,
    bssid        TEXT NOT NULL CHECK (length(trim(bssid)) > 0),
    rssi_dbm     INTEGER NOT NULL CHECK (rssi_dbm >= -120 AND rssi_dbm <= 0),
    freq_mhz     INTEGER NOT NULL CHECK (freq_mhz >= 2400 AND freq_mhz <= 7125)
);

CREATE INDEX IF NOT EXISTS idx_survey_scans_bssid
    ON public.survey_scans (bssid);

CREATE INDEX IF NOT EXISTS idx_survey_scans_scan_id
    ON public.survey_scans (scan_id);

CREATE INDEX IF NOT EXISTS idx_survey_scans_space
    ON public.survey_scans (building, floor, room);

-- -----------------------------------------------------------------------------
-- 2. Aggregated AP lookup table (rebuilt from public.survey_scans via RPC)
-- -----------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.access_points (
    bssid          TEXT PRIMARY KEY,
    building       TEXT NOT NULL,
    floor          TEXT NOT NULL,
    room           TEXT NOT NULL,
    band_ghz       NUMERIC(2,1) NOT NULL,
    median_rssi    INTEGER NOT NULL,
    sample_count   INTEGER NOT NULL,
    is_shared_zone BOOLEAN DEFAULT FALSE
);

-- -----------------------------------------------------------------------------
-- 3. RPC to rebuild public.access_points from public.survey_scans
--    - Normalizes bssid to lowercase (trimmed)
--    - Ignores noisy readings weaker than -85 dBm (keeps rssi_dbm >= -85)
--    - Ignores APs seen in fewer than 2 distinct scans
--    - Marks is_shared_zone = TRUE when a second room is within 10 dBm of top
--      room median RSSI for that AP
-- -----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.refresh_access_points()
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_count INTEGER;
BEGIN
    DELETE FROM public.access_points WHERE TRUE;

    WITH filtered AS (
        SELECT
            lower(trim(bssid)) AS bssid,
            scan_id,
            timestamp_ms,
            trim(building) AS building,
            trim(floor) AS floor,
            trim(room) AS room,
            rssi_dbm,
            freq_mhz
        FROM public.survey_scans
        WHERE rssi_dbm >= -85
    ),
    ap_totals AS (
        SELECT
            bssid,
            COUNT(DISTINCT scan_id)::INTEGER AS total_scans,
            (
                CASE
                    WHEN percentile_cont(0.5) WITHIN GROUP (ORDER BY freq_mhz) >= 5925 THEN 6.0
                    WHEN percentile_cont(0.5) WITHIN GROUP (ORDER BY freq_mhz) >= 5000 THEN 5.0
                    ELSE 2.4
                END
            )::NUMERIC(2,1) AS band_ghz
        FROM filtered
        GROUP BY bssid
        HAVING COUNT(DISTINCT scan_id) >= 2
    ),
    room_stats AS (
        SELECT
            f.bssid,
            f.building,
            f.floor,
            f.room,
            ROUND(percentile_cont(0.5) WITHIN GROUP (ORDER BY f.rssi_dbm))::INTEGER AS median_rssi,
            COUNT(DISTINCT f.scan_id)::INTEGER AS room_scans,
            MAX(f.timestamp_ms) AS latest_ts
        FROM filtered AS f
        INNER JOIN ap_totals AS t
            ON t.bssid = f.bssid
        GROUP BY f.bssid, f.building, f.floor, f.room
    ),
    ranked_rooms AS (
        SELECT
            bssid,
            building,
            floor,
            room,
            median_rssi,
            ROW_NUMBER() OVER (
                PARTITION BY bssid
                ORDER BY median_rssi DESC, room_scans DESC, latest_ts DESC,
                         building ASC, floor ASC, room ASC
            ) AS rn,
            LEAD(median_rssi) OVER (
                PARTITION BY bssid
                ORDER BY median_rssi DESC, room_scans DESC, latest_ts DESC,
                         building ASC, floor ASC, room ASC
            ) AS runner_up_rssi
        FROM room_stats
    )
    INSERT INTO public.access_points (
        bssid,
        building,
        floor,
        room,
        band_ghz,
        median_rssi,
        sample_count,
        is_shared_zone
    )
    SELECT
        r.bssid,
        r.building,
        r.floor,
        r.room,
        t.band_ghz,
        r.median_rssi,
        t.total_scans,
        CASE
            WHEN r.runner_up_rssi IS NOT NULL AND (r.median_rssi - r.runner_up_rssi) < 10
                THEN TRUE
            ELSE FALSE
        END AS is_shared_zone
    FROM ranked_rooms AS r
    INNER JOIN ap_totals AS t
        ON t.bssid = r.bssid
    WHERE r.rn = 1
    ORDER BY r.bssid;

    GET DIAGNOSTICS v_count = ROW_COUNT;
    RETURN v_count;
END;
$$;

-- -----------------------------------------------------------------------------
-- 4. Security & Row Level Security (private campus Wi-Fi data)
--    FastAPI connects server-side using SUPABASE_SERVICE_ROLE_KEY (`sb_secret_...`
--    or legacy `service_role`), bypassing RLS. Direct anon/authenticated access
--    is revoked so raw campus BSSIDs/SSIDs are never publicly exposed.
-- -----------------------------------------------------------------------------

ALTER TABLE public.survey_scans ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.access_points ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.survey_scans, public.access_points
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON SEQUENCE public.survey_scans_id_seq
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION public.refresh_access_points()
FROM PUBLIC, anon, authenticated;

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.survey_scans, public.access_points
TO service_role;

GRANT USAGE, SELECT ON SEQUENCE public.survey_scans_id_seq
TO service_role;

GRANT EXECUTE ON FUNCTION public.refresh_access_points()
TO service_role;
