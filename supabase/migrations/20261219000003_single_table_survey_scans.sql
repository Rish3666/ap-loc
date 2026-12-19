-- =============================================================================
-- ap-loc Single-Table Architecture (`public.survey_scans` only)
-- Hosted Supabase project : pro loc tra (ref: mneisdmohpqxtxcajzgc)
--
-- Keeps `public.survey_scans` as the sole table (preserving all existing rows
-- and `ssid` values). Replaces the duplicate `public.access_points` table and
-- refresh trigger with a live `security_invoker = true` view over `survey_scans`
-- including `ssid` and all scanned rooms (`>= 1` scan).
-- =============================================================================

-- 1. Remove the old 2-table trigger, refresh RPCs, and stored access_points table
DROP TRIGGER IF EXISTS trg_survey_scans_refresh_aps ON public.survey_scans;
DROP FUNCTION IF EXISTS private.refresh_access_points_after_insert();
DROP FUNCTION IF EXISTS public.refresh_access_points();
DROP INDEX IF EXISTS public.idx_access_points_priority_rssi;
DROP TABLE IF EXISTS public.access_points;

-- 2. Helpful index for live BSSID + RSSI aggregation on the single table
CREATE INDEX IF NOT EXISTS idx_survey_scans_bssid_rssi
    ON public.survey_scans (bssid, rssi_dbm DESC);

-- 3. Allow mobile clients (`sb_publishable_...`) to read & insert survey_scans
GRANT SELECT, INSERT ON TABLE public.survey_scans TO anon, authenticated;

DROP POLICY IF EXISTS "mobile_select_survey_scans" ON public.survey_scans;
CREATE POLICY "mobile_select_survey_scans"
    ON public.survey_scans
    FOR SELECT
    TO anon, authenticated
    USING (true);

-- 4. Live view `public.access_points` computed directly from `public.survey_scans`
--    (includes `ssid`, covers every scanned room with >= 1 scan)
CREATE OR REPLACE VIEW public.access_points
WITH (security_invoker = true) AS
WITH normalized AS (
    SELECT
        lower(trim(bssid)) AS bssid,
        NULLIF(trim(ssid), '') AS ssid,
        scan_id,
        timestamp_ms,
        trim(building) AS building,
        trim(floor) AS floor,
        trim(room) AS room,
        rssi_dbm,
        freq_mhz
    FROM public.survey_scans
),
ap_totals AS (
    SELECT
        bssid,
        COUNT(DISTINCT scan_id)::INTEGER AS sample_count,
        (
            CASE
                WHEN percentile_cont(0.5) WITHIN GROUP (ORDER BY freq_mhz) >= 5925 THEN 6.0
                WHEN percentile_cont(0.5) WITHIN GROUP (ORDER BY freq_mhz) >= 5000 THEN 5.0
                ELSE 2.4
            END
        )::NUMERIC(2,1) AS band_ghz,
        (ARRAY_AGG(ssid ORDER BY rssi_dbm DESC, timestamp_ms DESC) FILTER (WHERE ssid IS NOT NULL))[1] AS ssid
    FROM normalized
    GROUP BY bssid
),
room_stats AS (
    SELECT
        n.bssid,
        n.building,
        n.floor,
        n.room,
        ROUND(percentile_cont(0.5) WITHIN GROUP (ORDER BY n.rssi_dbm))::INTEGER AS median_rssi,
        COUNT(DISTINCT n.scan_id)::INTEGER AS room_scans,
        MAX(n.timestamp_ms) AS latest_ts
    FROM normalized AS n
    GROUP BY n.bssid, n.building, n.floor, n.room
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
SELECT
    r.bssid,
    COALESCE(t.ssid, 'hidden') AS ssid,
    r.building,
    r.floor,
    r.room,
    t.band_ghz,
    r.median_rssi,
    t.sample_count,
    CASE
        WHEN r.runner_up_rssi IS NOT NULL AND (r.median_rssi - r.runner_up_rssi) < 10
            THEN TRUE
        ELSE FALSE
    END AS is_shared_zone,
    (t.band_ghz >= 5.0) AS is_5ghz,
    CASE WHEN t.band_ghz >= 5.0 THEN 1 ELSE 2 END AS priority_rank
FROM ranked_rooms AS r
INNER JOIN ap_totals AS t
    ON t.bssid = r.bssid
WHERE r.rn = 1;

GRANT SELECT ON TABLE public.access_points TO anon, authenticated, service_role;
