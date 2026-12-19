-- =============================================================================
-- ap-loc Migration: Enforce No NULL Values & Prioritize 5 GHz in access_points
-- Hosted Supabase project : pro loc tra (ref: mneisdmohpqxtxcajzgc)
--
-- Backwards-compatible with the installed v0.0.2 mobile APK:
--   - Adds a BEFORE INSERT OR UPDATE trigger that coerces NULL/blank values
--     before NOT NULL constraints fire (so explicit JSON null from v0.0.2
--     still succeeds cleanly without leaving NULLs in the table).
--   - Adds `is_5ghz` and `priority_rank` (1 = 5/6 GHz, 2 = 2.4 GHz fallback)
--     to `public.access_points` without renaming or removing existing columns.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Backfill existing NULL/blank values in public.survey_scans & access_points
-- -----------------------------------------------------------------------------

UPDATE public.survey_scans
SET
    device_model = COALESCE(NULLIF(trim(device_model), ''), 'unknown'),
    spot         = COALESCE(NULLIF(trim(spot), ''), 'unspecified'),
    ssid         = COALESCE(NULLIF(trim(ssid), ''), 'hidden'),
    bssid        = lower(trim(bssid))
WHERE device_model IS NULL
   OR trim(device_model) = ''
   OR spot IS NULL
   OR trim(spot) = ''
   OR ssid IS NULL
   OR trim(ssid) = ''
   OR bssid <> lower(trim(bssid));

UPDATE public.access_points
SET is_shared_zone = FALSE
WHERE is_shared_zone IS NULL;

-- -----------------------------------------------------------------------------
-- 2. Enforce NOT NULL + defaults on both tables
-- -----------------------------------------------------------------------------

ALTER TABLE public.survey_scans
    ALTER COLUMN device_model SET DEFAULT 'unknown',
    ALTER COLUMN device_model SET NOT NULL,
    ALTER COLUMN spot SET DEFAULT 'unspecified',
    ALTER COLUMN spot SET NOT NULL,
    ALTER COLUMN ssid SET DEFAULT 'hidden',
    ALTER COLUMN ssid SET NOT NULL;

ALTER TABLE public.access_points
    ALTER COLUMN is_shared_zone SET DEFAULT FALSE,
    ALTER COLUMN is_shared_zone SET NOT NULL;

-- -----------------------------------------------------------------------------
-- 3. BEFORE INSERT OR UPDATE trigger to normalize NULL/blank values from clients
-- -----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION private.normalize_survey_scan_defaults()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public, pg_temp
AS $$
BEGIN
    NEW.device_model := COALESCE(NULLIF(trim(NEW.device_model), ''), 'unknown');
    NEW.spot         := COALESCE(NULLIF(trim(NEW.spot), ''), 'unspecified');
    NEW.ssid         := COALESCE(NULLIF(trim(NEW.ssid), ''), 'hidden');
    NEW.bssid        := lower(trim(NEW.bssid));
    NEW.building     := trim(NEW.building);
    NEW.floor        := trim(NEW.floor);
    NEW.room         := trim(NEW.room);
    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION private.normalize_survey_scan_defaults()
FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_survey_scans_normalize_defaults ON public.survey_scans;
CREATE TRIGGER trg_survey_scans_normalize_defaults
    BEFORE INSERT OR UPDATE ON public.survey_scans
    FOR EACH ROW
    EXECUTE FUNCTION private.normalize_survey_scan_defaults();

-- -----------------------------------------------------------------------------
-- 4. Add explicit 5 GHz priority columns & index to public.access_points
-- -----------------------------------------------------------------------------

ALTER TABLE public.access_points
    ADD COLUMN IF NOT EXISTS is_5ghz BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS priority_rank INTEGER NOT NULL DEFAULT 2
        CHECK (priority_rank IN (1, 2));

CREATE INDEX IF NOT EXISTS idx_access_points_priority_rssi
    ON public.access_points (priority_rank ASC, median_rssi DESC);

-- -----------------------------------------------------------------------------
-- 5. Update refresh_access_points() to populate is_5ghz & priority_rank
--    and sort 5 GHz / 6 GHz APs ahead of 2.4 GHz APs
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
        is_shared_zone,
        is_5ghz,
        priority_rank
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
        END AS is_shared_zone,
        (t.band_ghz >= 5.0) AS is_5ghz,
        CASE WHEN t.band_ghz >= 5.0 THEN 1 ELSE 2 END AS priority_rank
    FROM ranked_rooms AS r
    INNER JOIN ap_totals AS t
        ON t.bssid = r.bssid
    WHERE r.rn = 1
    ORDER BY
        CASE WHEN t.band_ghz >= 5.0 THEN 1 ELSE 2 END ASC,
        r.median_rssi DESC,
        r.bssid ASC;

    GET DIAGNOSTICS v_count = ROW_COUNT;
    RETURN v_count;
END;
$$;

-- Rebuild access_points immediately with priority columns populated
SELECT public.refresh_access_points();
