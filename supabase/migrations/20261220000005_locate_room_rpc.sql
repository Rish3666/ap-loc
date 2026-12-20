-- Reconcile live production faculty_locations schema/RLS drift and define
-- public.locate_room(p_scans jsonb) implementing Cent-Med Cosine powed_e
-- against public.survey_scans (strictly read-only prediction RPC).
--
-- Idempotent: safe to run on both fresh databases and existing production.

-- 1. Align public.faculty_locations columns with production (12 columns).
alter table public.faculty_locations
  alter column building drop not null,
  alter column floor drop not null,
  alter column room drop not null;

alter table public.faculty_locations
  add column if not exists availability text,
  add column if not exists note text;

-- 2. Owner-scoped authenticated RLS policies (faculty_id == auth.uid()::text).
drop policy if exists "faculty_locations_owner_insert" on public.faculty_locations;
create policy "faculty_locations_owner_insert"
  on public.faculty_locations
  for insert
  to authenticated
  with check ((auth.uid())::text = faculty_id);

drop policy if exists "faculty_locations_owner_update" on public.faculty_locations;
create policy "faculty_locations_owner_update"
  on public.faculty_locations
  for update
  to authenticated
  using ((auth.uid())::text = faculty_id)
  with check ((auth.uid())::text = faculty_id);

drop policy if exists "faculty_locations_owner_delete" on public.faculty_locations;
create policy "faculty_locations_owner_delete"
  on public.faculty_locations
  for delete
  to authenticated
  using ((auth.uid())::text = faculty_id);

-- 3. Live room localization RPC (Centroid Median Cosine powed_e, bssid[:16] max).
create or replace function public.locate_room(p_scans jsonb)
returns table(
  building text,
  floor text,
  room text,
  confidence double precision
)
language sql
stable
security definer
set search_path = public
as $function$
  with campus_ssids(ssid) as (
    values
      ('WOU_SMgmt'),
      ('WoU_Students'),
      ('WoUniversity Mgmt'),
      ('WoUniversity Students')
  ),
  display_overrides(room_key, display_name) as (
    values
      ('tutotial room 1', 'Tutorial room 1'),
      ('tutorial room 1', 'Tutorial room 1'),
      ('tutorial room 2', 'Tutorial room 2'),
      ('classroom 201', 'Classroom 201'),
      ('classroom 202', 'Classroom 202'),
      ('classroom 203', 'Classroom 203'),
      ('classroom 204', 'Classroom 204'),
      ('classroom 205', 'Classroom 205'),
      ('classroom 206', 'Classroom 206'),
      ('classroom 207', 'Classroom 207'),
      ('classroom 301', 'Classroom 301'),
      ('classroom 302', 'Classroom 302'),
      ('classroom 303', 'Classroom 303'),
      ('classroom 304', 'Classroom 304'),
      ('306', 'Classroom 306'),
      ('classroom 401', 'Classroom 401'),
      ('classroom 402', 'Classroom 402'),
      ('computer lab', 'Computer Lab'),
      ('language lab & arbitration centre', 'Language Lab & Arbitration Centre'),
      ('faculty room 2', 'Faculty room 2'),
      ('seminar hall', 'Seminar Hall'),
      ('moot court (e-008)', 'Moot Court (E-008)'),
      ('e-010 (boys common room)', 'E-010 (Boys Common Room)'),
      ('e-013 (library)', 'E-013 (Library)'),
      ('administration & examination department (e-014)', 'Administration & Examination Department (E-014)')
  ),
  query_aps as (
    select
      left(lower(btrim(elem->>'bssid')), 16) as ap_key,
      greatest(-100.0, least(0.0, max((elem->>'rssi_dbm')::double precision))) as rssi
    from jsonb_array_elements(
      case
        when p_scans is not null and jsonb_typeof(p_scans) = 'array' then p_scans
        else '[]'::jsonb
      end
    ) as elem
    where jsonb_typeof(elem) = 'object'
      and (elem->>'ssid') in (select ssid from campus_ssids)
      and length(btrim(coalesce(elem->>'bssid', ''))) >= 16
      and (elem->>'rssi_dbm') is not null
    group by 1
  ),
  query_pow as (
    select
      ap_key,
      case
        when rssi <= -100.0 then 0.0
        else power((rssi + 100.0) / 100.0, exp(1.0))
      end as qp
    from query_aps
  ),
  query_norm as (
    select sqrt(coalesce(sum(qp * qp), 0.0)) as q_norm
    from query_pow
    where qp > 0.0
  ),
  grouped_scans as (
    select
      s.scan_id,
      case
        when lower(btrim(s.building)) = 'law-block' then 'Law-block'
        else btrim(s.building)
      end as building,
      btrim(s.floor) as floor,
      case
        when lower(btrim(s.room)) = 'tutotial room 1' then 'tutorial room 1'
        else lower(btrim(s.room))
      end as room_key,
      btrim(s.room) as raw_room,
      left(lower(btrim(s.bssid)), 16) as ap_key,
      max(s.rssi_dbm)::double precision as rssi
    from public.survey_scans s
    where s.ssid in (select ssid from campus_ssids)
    group by 1, 2, 3, 4, 5, 6
  ),
  room_scans as (
    select distinct building, floor, room_key, scan_id
    from grouped_scans
  ),
  room_display as (
    select
      gs.building,
      gs.floor,
      gs.room_key,
      coalesce(ov.display_name, min(gs.raw_room)) as room_name
    from grouped_scans gs
    left join display_overrides ov on ov.room_key = gs.room_key
    group by gs.building, gs.floor, gs.room_key, ov.display_name
  ),
  room_ap_keys as (
    select distinct building, floor, room_key, ap_key
    from grouped_scans
  ),
  room_matrix as (
    select
      rs.building,
      rs.floor,
      rs.room_key,
      rk.ap_key,
      coalesce(gs.rssi, -100.0) as rssi
    from room_scans rs
    join room_ap_keys rk
      on rk.building = rs.building
     and rk.floor = rs.floor
     and rk.room_key = rs.room_key
    left join grouped_scans gs
      on gs.scan_id = rs.scan_id
     and gs.ap_key = rk.ap_key
  ),
  centroids as (
    select
      building,
      floor,
      room_key,
      ap_key,
      percentile_cont(0.5) within group (order by rssi) as med_rssi
    from room_matrix
    group by building, floor, room_key, ap_key
  ),
  centroid_pow as (
    select
      building,
      floor,
      room_key,
      ap_key,
      case
        when med_rssi <= -100.0 then 0.0
        else power((med_rssi + 100.0) / 100.0, exp(1.0))
      end as rp
    from centroids
    where med_rssi > -100.0
  ),
  room_norms as (
    select
      building,
      floor,
      room_key,
      sqrt(coalesce(sum(rp * rp), 0.0)) as r_norm
    from centroid_pow
    group by building, floor, room_key
  ),
  dots as (
    select
      cp.building,
      cp.floor,
      cp.room_key,
      sum(qp.qp * cp.rp) as dot_val
    from centroid_pow cp
    join query_pow qp on qp.ap_key = cp.ap_key
    where qp.qp > 0.0
    group by cp.building, cp.floor, cp.room_key
  ),
  scored as (
    select
      rd.building,
      rd.floor,
      rd.room_name as room,
      case
        when qn.q_norm = 0.0 or rn.r_norm = 0.0 then 0.0
        else least(1.0, greatest(0.0, coalesce(d.dot_val, 0.0) / (qn.q_norm * rn.r_norm)))
      end as confidence
    from room_display rd
    join room_norms rn
      on rn.building = rd.building
     and rn.floor = rd.floor
     and rn.room_key = rd.room_key
    cross join query_norm qn
    left join dots d
      on d.building = rd.building
     and d.floor = rd.floor
     and d.room_key = rd.room_key
  )
  select building, floor, room, confidence
  from scored
  where confidence > 0.0
  order by confidence desc, floor asc, room asc
  limit 1;
$function$;

revoke all on function public.locate_room(jsonb) from public;
grant execute on function public.locate_room(jsonb) to authenticated, anon;
